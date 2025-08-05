# Fluxidominus Lab Control Program

Fluxidominus is an open-source, modular laboratory automation and optimization system purpose-built for flow chemistry experiments. It combines an extensible Python backend with a rich Flutter-based frontend to deliver scalable control, real-time data analysis, and advanced reaction optimization capabilities.

---

## Features

- Multi-Device Integration: Control and monitor lab devices across manufacturers.
- Drag-and-Drop Flow Design: Create experimental setups with the visual Flow Sketcher.
- Workflow Automation: Build complex procedures using the Script Builder and reusable logic blocks.
- Real-Time Data Handling: Stream, visualize, and compare experiment data in real time.
- Optimization Engine: Integrate with tools like [Summit](https://github.com/aspuru-guzik-group/summit) for autonomous optimization.
- Cross-Platform UI: Use via desktop, web, or mobile — all powered by Flutter.
- Dual Database System: Leverages MySQL for configuration data and MongoDB for high-frequency experiment data.

---

## Directory Structure

Here's a summarized breakdown of the repository:

```
Fluxidominus/
│   LICENSE
│   main.py                # Application entry point
│
├───config/
│   └───devices/
│       standard.py        # Device configuration templates
│
├───core/                  # Python backend logic
│   ├───Communication/     # Messaging and authentication (e.g., MQTT)
│   ├───Control/           # Command execution logic
│   ├───Data/              # Data models and experiment/database logic
│   ├───Diagnostics/       # Logging and data capture
│   ├───Fluids/            # Flowpath definition and handling
│   ├───Optimization/      # Optimization logic, algorithms, and models
│   ├───UI/                # Script generation and flowpath parsing
│   └───Utils/             # Utilities and subprocess handlers
│
├───docs/                  # Documentation (to be expanded)
│
├───examples/              # Example experiment runners
│   ├───main_optimizing.py
│   └───slug_tracker.py
│
└───UI/                    # Flutter frontend
    ├───assets/            # Images and branding
    ├───lib/               # Main Dart source files
    │   ├───communication/
    │   ├───config/
    │   ├───event_handlers/
    │   ├───includes/
    │   ├───save/
    │   ├───utils/
    │   └───widgets/
    │       ├───flowsketcher/      # Flow diagram tools
    │       ├───script_generator/  # Workflow automation UI
    │       ├───optimization_tab/  # Optimization algorithm controls
    │       ├───gauges/, graphing/, forms/, etc.
    │       └───test_creator/      # Test builder interface
    └───web/               # Web-specific assets and manifest
```

---

## Installation

### Backend Setup (Python)

```bash
cd FLuxidominus
python -m venv venv
source venv/bin/activate  # or venv\Scripts\activate
pip install -r requirements.txt
python main.py
```

### Frontend Setup (Flutter)

```bash
cd UI
flutter pub get
flutter run -d chrome  # or another device
```

---

## How to Use

1. Design your experiment in the *Flow Sketcher* (graphical drag-and-drop).
2. Automate your procedure in *Script Builder* using preconfigured commands.
3. Start the experiment via the dashboard UI.
4. Monitor results in real-time, compare with historical runs, and optionally apply optimization algorithms.

---

## Optimization Capabilities

Supports seamless integration with Summit for Bayesian optimization (SOBO), and includes experimental models using LSTM and evolutionary strategies.

---

## Contributing

Interested in contributing device drivers, UI components, or optimization strategies?

- Fork the repository
- Make your changes
- Submit a pull request with a detailed explanation

---

## License

This project is licensed under the MIT License. See `LICENSE` for more details.

---

## Contact

CSIR Research Development & Innovation Office  
📧 enquiries@csir.co.za