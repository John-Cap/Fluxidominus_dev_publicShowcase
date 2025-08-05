import 'package:flutter_flow_chart/config/UI/brokers_and_topics.dart';
import 'package:flutter_flow_chart/widgets/gauges/gauge_widgets.dart';

abstract class GaugeReceiving {
  static Map<String, Map<int, Map<String, dynamic>>> eligibleForGauge = {
    //Topics might have multiple gauges, each topic's gauges have index 0 -> n
    "subflow/hotcoil1/tele": {
      0: {
        "gaugeType": GaugeWithSlider, //Use as pointer?
        "cmndName": 'temp',
        "unit": 'deg',
        "deviceName": 'hotcoil1',
        "deviceValueName": '',
        "address": const ["tele", "state", "temp"],
        "min": 0,
        "max": 100,
        "initialValue": 0,
        "maxValue": 100,
        "cmndTopic": MqttTopics.getCmndTopic('hotcoil1'),
        "name": 'Hotcoil 1 Temp',
        "unitMultiplier": 1
      },
    },
    "subflow/vapourtecR4P1700/tele": {
      0: {
        "gaugeType": SemiCircularGauge,
        "name": 'R4 - Pressure A',
        "unit": 'Bar',
        "deviceName": 'vapourtecR4P1700',
        "deviceValueName": '',
        "address": const ["tele", "state", "pressPumpA"],
        "maxValue": 25,
        "cmndTopic": '',
        "cmndName": '',
        "unitMultiplier": 1,
      },
      1: {
        "gaugeType": GaugeWithSlider,
        "name": 'R4 - Pump A Flowrate',
        "cmndName": 'pafr',
        "unit": 'mL/min',
        "deviceName": 'vapourtecR4P1700',
        "deviceValueName": '',
        "address": const ["tele", "state", "flowRatePumpA"],
        "min": 0,
        "max": 6,
        "initialValue": 0,
        "maxValue": 6,
        "cmndTopic": MqttTopics.getCmndTopic('vapourtecR4P1700'),
        "unitMultiplier": 0.001,
      },
      2: {
        "gaugeType": SemiCircularGauge,
        "name": 'R4 - Pressure B',
        "unit": 'Bar',
        "deviceName": 'vapourtecR4P1700',
        "deviceValueName": '',
        "address": const ["tele", "state", "pressPumpB"],
        "maxValue": 25,
        "cmndTopic": '',
        "cmndName": '',
        "unitMultiplier": 1,
      },
      3: {
        "gaugeType": GaugeWithSlider,
        "name": 'R4 - Pump B Flowrate',
        "cmndName": 'pbfr',
        "unit": 'mL/min',
        "deviceName": 'vapourtecR4P1700',
        "deviceValueName": '',
        "address": const ["tele", "state", "flowRatePumpB"],
        "min": 0,
        "max": 6,
        "initialValue": 0,
        "maxValue": 6,
        "cmndTopic": MqttTopics.getCmndTopic('vapourtecR4P1700'),
        "unitMultiplier": 0.001,
      },
      4: {
        "gaugeType": SemiCircularGauge,
        "name": 'R4 - System Pressure',
        "unit": 'Bar',
        "deviceName": 'vapourtecR4P1700',
        "deviceValueName": '',
        "address": const ["tele", "state", "pressSystem"],
        "maxValue": 15,
        "cmndTopic": '',
        "cmndName": '',
        "unitMultiplier": 1,
      },
    },
  };
}

abstract class GraphReceiving {
  static Map<String, Map<String, dynamic>> eligibleForGraphing = {
    "subflow/hotcoil1/tele": {
      "temp": {
        "title": "Hotcoil 1 - Temperature",
        "xAxisTitle": "Time",
        "yAxisTitle": "Deg",
        "maxDataPoints": 1000,
        "idStreaming": "hotcoil1_temp",
      },
    },
    "subflow/vapourtecR4P1700/tele": {
      "pressPumpA": {
        "title": "R4 - Pump A Pressure",
        "xAxisTitle": "Time",
        "yAxisTitle": "Bar",
        "maxDataPoints": 1000,
        "idStreaming": "vapourtecR4P1700_pressA",
      },
      "pressPumpB": {
        "title": "R4 - Pump B Pressure",
        "xAxisTitle": "Time",
        "yAxisTitle": "Bar",
        "maxDataPoints": 1000,
        "idStreaming": "vapourtecR4P1700_pressB",
      },
      "pressSystem": {
        "title": "R4 - System Pressure",
        "xAxisTitle": "Time",
        "yAxisTitle": "Bar",
        "maxDataPoints": 1000,
        "idStreaming": "vapourtecR4P1700_pressSystem",
      },
    },
  };
}
