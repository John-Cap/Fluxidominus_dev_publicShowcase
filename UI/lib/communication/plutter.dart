import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_flow_chart/config/UI/backend_return.dart';
import 'package:flutter_flow_chart/config/UI/brokers_and_topics.dart';
import 'package:flutter_flow_chart/event_handlers/handle_received.dart';
import 'package:flutter_flow_chart/widgets/authentication/login_page.dart';
import 'package:flutter_flow_chart/widgets/flowsketcher/flutter_flow_chart.dart';
import '../config/UI/gauging.dart';
import '../widgets/flowsketcher/sketcher.dart';
import 'package:flutter_flow_chart/widgets/graphing/graph_panel.dart';
import 'package:flutter_flow_chart/widgets/script_generator/script_generator.dart';
import 'package:flutter_flow_chart/utils/timing.dart';
import 'package:mqtt_client/mqtt_browser_client.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:uuid/uuid.dart';

import '../widgets/gauges/gauge_widgets.dart';

class MqttService extends ChangeNotifier {
  late MqttClient client;
  final int port;
  final String server;
  Map<String, String> topicsCmnd = MqttTopics.getCmndTopics();
  Map<String, String> topicsTele = MqttTopics.getTeleTopics();
  Map<String, String> topicsUI = MqttTopics.getUITopics();
  Map<String, dynamic> lastMsgFromTopic = {};
  final builder = MqttClientPayloadBuilder();
  List<String> availableDevices = [];

  double minTeleGap = 0.25;

  Map<String, Map<String, dynamic>> currFlowScript = {};
  String currDashboardJson = '{"elements":[]}';
  late Dashboard currDashboard;

  late FlowSketcher flowSketcher;
  late GlobalKey<FlowSketcherState> flowSketcherKey;
  final flowtracking = ValueNotifier<Map<String, dynamic>>({});
  EpochDelta flowtrackingZerotime = EpochDelta();

  late ScriptGeneratorWidget scriptGeneratorWidget;
  late GlobalKey<ScriptGeneratorWidgetState> scriptGeneratorWidgetKey;

  //Map<String, dynamic> currDashboard = {};
  Map<String, List<Map<String, dynamic>>> currTestScriptBlocks = {};

  ///////////////////////////////////////////////////
  //Graphs
  // Variables to hold x-axis time limits
  double timeBracketMin = 0;
  double timeBracketMax = 120;
  //Track which already created
  Set<String> alreadyGraphed = {};
  //Eligible for graphing and what to graph
  Map<String, Map<String, dynamic>> eligibleForGraphing =
      GraphReceiving.eligibleForGraphing;
  //Gauges
  Set<String> alreadyGauged = {};
  List<GaugeWidget> dynamicGaugeWidgets = [];
  Map<String, Map<int, Map<String, dynamic>>> eligibleForGauge =
      GaugeReceiving.eligibleForGauge;

  //

  //Optimization
  Map<String, dynamic> optimizationDetails = {};
  ValueNotifier<List<Map<String, Map<String, double>>>> resultHistory =
      ValueNotifier([]);
  ValueNotifier<Map<String, double>> recommendedParams = ValueNotifier({});
  Map<String, double> bestParametres = {};
  ValueNotifier<double> lastYield = ValueNotifier(0);
  ValueNotifier<bool> goOptimization = ValueNotifier(false);

  ValueNotifier<String> optPageComment = ValueNotifier("");
  // List<String> objectiveFunctions = [];

  // Mock options for optimizer and objective function
  final List<String> optimizationOptions = [
    "SUMMIT_SOBO",
    "SUMMIT_MOBO_ADD",
    "EVOLUTIONARY_CUST_1",
    "EVOLUTIONARY_CUST_2",
    "EVOLUTIONARY_CUST_3"
  ];
  final List<String> objectiveFunctions = [
    "BMC_WJ_IR_ALLYL_BROMIDE_599",
    "BMC_WJ_IR_ALLYL_IODIDE_599",
    "TENSORSENSE_V_2_IR_599",
    "TENSORSENSE_V_3_IR+NMR_599"
  ];

  //
  //////////////////////////////////////////////////////////////////////////
  //Data streams
  Map<String, List<String>> teleToCollect = {};

  Map<String, ValueNotifier<List<PlotData>>> teleDataNotifiers = {};
  Map<String, ValueNotifier<List<List<double>>>> dbStreamDataNotifiers = {};
  ValueNotifier<List<PlotData>> _reactIR702L1PlotDataNotifier =
      ValueNotifier([]);

  ValueNotifier<List<PlotData>> get reactIR702L1PlotDataNotifier =>
      _reactIR702L1PlotDataNotifier;

  set reactIR702L1PlotDataNotifier(ValueNotifier<List<PlotData>> value) {
    _reactIR702L1PlotDataNotifier = value;
  }

  EpochDelta epochDelta = EpochDelta();

  Map<String, EpochDelta> lastReceivedTime = {};
  Map<String, ValueNotifier> backendReturn = BackendReturn().backendReturn;
  //////////////////////////////////////////////////////////////////////////

  //Authentication
  Authenticator authenticator = Authenticator();

  bool runTest = false;
  ValueNotifier<bool> testRunning = ValueNotifier(false);

  late GraphWidgets graphWidgets;

  late Receiving receiving = Receiving(mqttService: this);

  //Construct.
  MqttService(this.server, this.port) {
    try {
      Timer.periodic(const Duration(seconds: 1), (timer) {
        flowtracking.notifyListeners();
      });
    } catch (e) {
      //print("WJ - Error in constructor: $e");
    }
    graphWidgets = GraphWidgets(this);
  }
  //

  Future<void> initializeMQTTClient() async {
    String identifier = 'flutter_client_${Uuid().v4()}';
    client = MqttBrowserClient(server, identifier);
    client.port = port;
    client.logging(on: false);
    client.keepAlivePeriod = 20;
    client.onConnected = onConnected;
    client.onSubscribed = onSubscribed;
    client.autoReconnect = true;
    //client.onDisconnected = onDisconnected;
    client.resubscribeOnAutoReconnect = true;
    //client.onAutoReconnected = onConnected;

    final connMess = MqttConnectMessage()
        .withClientIdentifier(identifier)
        .startClean()
        .withWillQos(MqttQos.atMostOnce);

    client.connectionMessage = connMess;
  }

  Future<void> connect() async {
    try {
      print('WJ - Initializing Mqtt Browser Client');
      await initializeMQTTClient();
      print('WJ - Attempting to connect');
      MqttClientConnectionStatus? status = await client.connect();
      print('WJ - Connection state $status');
      if (status != null &&
          status.state.toString() != 'MqttConnectionState.disconnected') {
        print(
            'WJ - MqttClientConnectionStatus returned ${status.state.toString()}!');
        client.updates!.listen(onMessage);
      }
    } catch (e) {
      print('WJ - Connection failed: $e');
    }
  }

  void onSubscribed(String topic) {
    print('Subscribed to $topic');
  }

  void onMessage(List<MqttReceivedMessage<MqttMessage>> event) {
    final MqttPublishMessage recMess = event[0].payload as MqttPublishMessage;
    final String topic = event[0].topic;

    // Decode payload
    final String message =
        MqttPublishPayload.bytesToStringAsString(recMess.payload.message);

    Map<String, dynamic> messageMap;
    try {
      messageMap = jsonDecode(message);
    } catch (e) {
      print('MQTT: Failed to decode JSON on topic $topic: $e');
      return;
    }

    // Cache latest message
    lastMsgFromTopic[topic] = messageMap;

    // Ensure timestamp tracking
    if (!lastReceivedTime.containsKey(topic)) {
      lastReceivedTime[topic] = EpochDelta();
    }

    // Optional: dynamic graph or gauge creation
    maybeCreateGraphsForTopic(topic, messageMap);
    maybeCreateGaugesForTopic(topic);

    // Dispatch message to registered handler
    receiving.route(topic, messageMap);
  }

  void onConnected() {
    topicsTele.forEach((key, value) {
      if (client.getSubscriptionsStatus(value).name == 'doesNotExist') {
        print('WJ - topic $value is being subscribed to!');
        client.subscribe(value, MqttQos.atMostOnce);
      }
    });
    topicsUI.forEach((key, value) {
      //print('WJ - ${client.getSubscriptionsStatus(value).name}');
      if (client.getSubscriptionsStatus(value).name == 'doesNotExist') {
        print('WJ - topic $value is being subscribed to!');
        client.subscribe(value, MqttQos.atMostOnce);
      }
    });
  }

  void publish(String topic, String message,
      {MqttQos qos = MqttQos.exactlyOnce}) {
    if (client.connectionStatus.toString() == 'disconnected') {}
    builder.clear();
    builder.addString(message);
    client.publishMessage(topic, qos, builder.payload!);
  }

  //Util methods
  void maybeCreateGraphsForTopic(
      String topic, Map<String, dynamic> messageMap) {
    if (!eligibleForGraphing.containsKey(topic)) return;

    var teleMap = messageMap["tele"]?["state"];
    if (teleMap == null) return;

    eligibleForGraphing[topic]!.forEach((teleKey, config) {
      if (teleMap.containsKey(teleKey)) {
        String uniqueGraphID = "${topic}_$teleKey";
        if (!alreadyGraphed.contains(uniqueGraphID)) {
          graphWidgets.addUnifiedTimeSeriesWidget(
            title: config['title'],
            xAxisTitle: config['xAxisTitle'],
            yAxisTitle: config['yAxisTitle'],
            mqttService: this,
            maxDataPoints: config['maxDataPoints'],
            teleKey: teleKey,
            idTele: topic,
            idStreaming: config['idStreaming'],
          );
          alreadyGraphed.add(uniqueGraphID);
          print("Graph added for $uniqueGraphID");
        }
      }
    });
  }

  //Gauges
  void maybeCreateGaugesForTopic(String topic) {
    if (!eligibleForGauge.containsKey(topic)) return;

    eligibleForGauge[topic]!.forEach((index, config) {
      String uniqueID = "$topic:${config['name']}";
      if (alreadyGauged.contains(uniqueID)) return;

      Type gaugeType = config["gaugeType"];
      late GaugeWidget widget;

      if (gaugeType == GaugeWithSlider) {
        widget = GaugeWithSlider(
          name: config["name"],
          unit: config["unit"],
          deviceName: config["deviceName"],
          deviceValueName: config["deviceValueName"],
          mqttService: this,
          topic: topic,
          address: List<String>.from(config["address"]),
          min: config["min"],
          max: config["max"],
          initialValue: config["initialValue"],
          maxValue: config["maxValue"],
          cmndTopic: config["cmndTopic"],
          cmndName: config["cmndName"],
          unitMultiplier: config["unitMultiplier"],
        );
      } else if (gaugeType == SemiCircularGauge) {
        widget = SemiCircularGauge(
          name: config["name"],
          unit: config["unit"],
          deviceName: config["deviceName"],
          deviceValueName: config["deviceValueName"],
          mqttService: this,
          topic: topic,
          address: List<String>.from(config["address"]),
          maxValue: config["maxValue"],
          cmndTopic: config["cmndTopic"],
          cmndName: config["cmndName"],
          unitMultiplier: config["unitMultiplier"],
        );
      } else {
        print("Unsupported gauge type for $uniqueID");
        return;
      }

      dynamicGaugeWidgets.add(widget);
      alreadyGauged.add(uniqueID);
      print("Gauge added: $uniqueID");
      notifyListeners();
    });
  }
}
