import 'package:flutter/cupertino.dart';

class BackendReturn {
  Map<String, ValueNotifier> backendReturn = {
    "getAllExpWidgetInfo": ValueNotifier({}),
    "loadTestrun": ValueNotifier({})
  };
}
