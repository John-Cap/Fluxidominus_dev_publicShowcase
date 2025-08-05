import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_flow_chart/config/UI/brokers_and_topics.dart';
import 'package:flutter_flow_chart/config/UI/gauging.dart';
import 'package:flutter_flow_chart/communication/plutter.dart';
import 'package:flutter_flow_chart/widgets/gauges/gauge_widgets.dart';
import 'package:flutter_flow_chart/widgets/graphing/graph_panel.dart';
import 'package:flutter_flow_chart/config/UI/script_builder/hardcoded_tele_templates.dart';

class Receiving {
  final MqttService mqttService;

  final Map<String, void Function(String topic, Map<String, dynamic>)>
      handlers = {};
  Map<String, Map<String, dynamic>> eligibleForGraphing =
      GraphReceiving.eligibleForGraphing;
  Map<String, Map<int, Map<String, dynamic>>> eligibleForGauging =
      GaugeReceiving.eligibleForGauge;
  Set<String> alreadyGraphed = {};
  Set<String> alreadyGauged = {};
  List<GaugeWidget> dynamicGaugeWidgets = [];

  Receiving({required this.mqttService}) {
    _registerHandlers();
  }

  void _registerHandlers() {
    handlers.addAll({
      "LoginPageWidget": _handleLoginPage,
      "pingUI": _handlePing,
      MqttTopics.getUITopic("FlowTrackerIn"): _handleFlowTracking,
      "ui/opt/out": _handleOptimization,
      "ui/dbStreaming/out": _handleDbStreaming,
      "ui/dbCmnd/ret": _handleDbCommand,
      "subflow/flowsynmaxi2/tele": _handleTele,
      "subflow/vapourtecR4P1700/tele": _handleTele,
      "subflow/hotcoil1/tele": _handleTele,
      "subflow/reactIR702L1/tele": _handleReactIR702L1,
    });
  }

  void route(String topic, Map<String, dynamic> messageMap) {
    // _maybeCreateGraphsForTopic(topic, messageMap);
    _maybeCreateGaugesForTopic(topic);
    for (final key in handlers.keys) {
      if (key == topic || messageMap.containsKey(key)) {
        handlers[key]!(topic, messageMap);
        return;
      }
    }
    print("No handler registered for topic: $topic");
  }

  /*
  void _maybeCreateGraphsForTopic(
      String topic, Map<String, dynamic> messageMap) {
    //TODO - trigger rebuild without having to tab away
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
            mqttService: mqttService,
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
*/
  //Gauges
  void _maybeCreateGaugesForTopic(String topic) {
    //TODO - trigger rebuild without having to tab away
    if (!eligibleForGauging.containsKey(topic)) return;

    eligibleForGauging[topic]!.forEach((index, config) {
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
          mqttService: mqttService,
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
          mqttService: mqttService,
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
    });
  }

  //Handle methods
  void _handleLoginPage(String topic, Map<String, dynamic> msg) {
    final auth = msg["LoginPageWidget"];
    if (auth["authenticated"] == true) {
      mqttService.authenticator
        ..signedIn = true
        ..signInFailed = false;
      print("WJ - Sign in successful!");
    } else {
      mqttService.authenticator
        ..signedIn = false
        ..signInFailed = true;
      print("WJ - Sign in failed!");
    }
  }

  void _handlePing(String topic, Map<String, dynamic> _) {
    mqttService.publish("ui/ping/in", jsonEncode({"pingUI": true}));
  }

  void _handleFlowTracking(String topic, Map<String, dynamic> msg) {
    mqttService.flowtracking.value = msg;
    mqttService.flowtrackingZerotime.reset();
  }

  void _handleOptimization(String topic, Map<String, dynamic> msg) {
    final mqtt = mqttService;
    final optInfo = msg["optInfo"];
    if (optInfo != null) {
      final eval = optInfo["eval"];
      if (eval != null) {
        if (eval.containsKey("yield")) {
          mqtt.lastYield.value = eval["yield"];
        } else if (eval.containsKey("maxYield")) {
          mqtt.lastYield.value = eval["maxYield"];
          mqtt.goOptimization.value = false;
        }
      }

      final debug = optInfo["debugInfo"];
      if (debug != null && debug.containsKey("optPageComment")) {
        mqtt.optPageComment.value = debug["optPageComment"];
      }

      final params = optInfo["recommendedParams"];
      if (params != null) {
        mqtt.recommendedParams.value = {
          "Temperature": params["Temperature"],
          "Flowrate": params["Flowrate"]
        };
      }

      final result = optInfo["recommendationResult"];
      if (result != null) {
        double yield = result["yield"] ?? 0;
        mqtt.resultHistory.value = [
          ...mqtt.resultHistory.value,
          {'recommendation': result}
        ];
        if (yield > mqtt.lastYield.value) {
          mqtt.bestParametres = {
            'Temperature': result['Temperature'] ?? 0,
            'Flowrate': result['Flowrate'] ?? 0
          };
          mqtt.lastYield.value = yield;
        }
      }
    }

    if (msg["goOptimization"] == true) {
      mqtt.lastYield.value = 0;
      mqtt.resultHistory.value = [];
      mqtt.goOptimization.value = true;
    }
  }

  void _handleTele(String topic, Map<String, dynamic> msg) {
    final mqtt = mqttService;
    if (mqtt.lastReceivedTime[topic]!.secSinceEpoch() < mqtt.minTeleGap) return;
    mqtt.lastReceivedTime[topic]?.reset();

    if (!mqtt.teleToCollect.containsKey(topic)) return;

    for (var x in mqtt.teleToCollect[topic]!) {
      final id = "${topic}_$x";
      mqtt.teleDataNotifiers[id]?.value = [
        ...mqtt.teleDataNotifiers[id]!.value,
        PlotData(
          mqtt.epochDelta.secSinceEpoch().toDouble(),
          HardcodedTeleKeys.getTeleVal(msg, x),
        )
      ];
    }
  }

  void _handleDbStreaming(String topic, Map<String, dynamic> msg) {
    final dbMap = msg["dbStreaming"];
    final id = dbMap.keys.first;
    if (!mqttService.dbStreamDataNotifiers.containsKey(id)) {
      mqttService.dbStreamDataNotifiers[id] = ValueNotifier([]);
    }
    mqttService.dbStreamDataNotifiers[id]!.value.addAll(dbMap[id]);
  }

  void _handleDbCommand(String topic, Map<String, dynamic> msg) {
    final mqtt = mqttService;

    if (msg.containsKey("searchForTest")) {
      mqtt.backendReturn["searchForTest"]!.value = msg["searchForTest"];
    } else if (msg.containsKey("getAllExpWidgetInfo")) {
      mqtt.backendReturn["getAllExpWidgetInfo"]!.value =
          msg["getAllExpWidgetInfo"];
    } else if (msg.containsKey("createReplicate")) {
      mqtt.backendReturn["getAllExpWidgetInfo"]!.value = msg["createReplicate"];
    } else if (msg.containsKey("handleStreamRequest")) {
      final sub = msg["handleStreamRequest"];
      final id = sub.keys.first;
      if (!mqtt.dbStreamDataNotifiers.containsKey(id)) {
        mqtt.dbStreamDataNotifiers[id] = ValueNotifier([]);
      }
      final rawData =
          (sub[id] as List).map((e) => List<double>.from(e)).toList();
      mqtt.dbStreamDataNotifiers[id]!.value += rawData;
    } else if (msg.containsKey("runTest")) {
      mqtt.runTest = msg["runTest"];
      mqtt.testRunning.value = msg["runTest"];
      if (msg["runTest"] == true) mqtt.epochDelta.reset();
    }
  }

  void _handleReactIR702L1(String topic, Map<String, dynamic> msg) {
    final raw = (msg["tele"]["state"]["data"]).cast<double>();
    mqttService.reactIR702L1PlotDataNotifier.value = IRPlotData().parse(raw);
  }
}
