import 'package:flutter/material.dart';
import 'package:flutter_flow_chart/communication/plutter.dart';
import 'package:flutter_flow_chart/config/UI/default.dart';
import 'package:flutter_flow_chart/widgets/tabs/tab_box.dart';

import 'widgets/authentication/login_page.dart';

//
void main() async {
  // MqttService thisMqttService =
  // MqttService('ws://pta-smartlab.csir.co.za', 9001);
  MqttService thisMqttService = MqttService('ws://146.64.129.34', 11001);
  // MqttService thisMqttService = MqttService('ws://172.30.243.138', 9001);

  await thisMqttService.initializeMQTTClient();
  await thisMqttService.connect();
  runApp(FluxidominusHome(
    mqttService: thisMqttService,
  ));
}

class FluxidominusHome extends StatelessWidget {
  final MqttService mqttService;

  const FluxidominusHome({super.key, required this.mqttService});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Dynamic TabBar Demo',
      theme: ThemeData(
        useMaterial3: true,
      ),
      home: MyHomePage(
        title: 'FluxiDominus Demo',
        mqttService: mqttService,
      ),
      initialRoute: '/home',
      routes: {
        // '/login': (context) => MyLoginPage(
        //       mqttService: mqttService,
        //       title: 'Hello there! Please sign in with your organizational ID',
        //     ),
        '/home': (context) => MyHomePage(
              title: 'FluxiDominus Demo',
              mqttService: mqttService,
            ),
      },
    );
  }
}

class MyHomePage extends StatelessWidget {
  const MyHomePage({super.key, required this.title, required this.mqttService});
  final String title;
  final MqttService mqttService;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: TabBox(
        title: 'FluxiDominus Flowchem Suite',
        tabs: FluxiDominusDefTabs(mqttService: mqttService).tabs,
      ),
    );
  }
}

class MyLoginPage extends StatelessWidget {
  const MyLoginPage({
    super.key,
    required this.title,
    required this.mqttService,
  });
  final String title;
  final MqttService mqttService;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LoginPage(mqttService: mqttService),
    );
  }
}
