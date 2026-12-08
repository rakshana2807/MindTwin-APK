# MindTwin AI — Hardware Module

*Part of MindTwin AI — **Wearable-Integrated Digital Twin-Based Personalised Mental Healthcare and Wellness Monitoring Platform***

This module represents the **Wearable-Based Physiological and Activity Monitoring System** for optional ESP32 hardware telemetry.

## Scope & Components
- **Microcontroller**: ESP32 wearable wristband firmware and sensor sampling pipeline
- **MAX30102**: Optical photoplethysmography (PPG) sensor for Heart Rate (bpm) and estimated SpO2 (%)
- **GSR Sensor**: Galvanic Skin Response sensor measuring Electrodermal Activity (EDA in uS)
- **MPU6050**: 6-axis Accelerometer & Gyroscope for movement classification and activity/step tracking
- **Temperature Sensor**: Skin temperature monitoring (degrees Celsius)
- **Bluetooth Low Energy (BLE) Integration**: GATT service and characteristic notifications streaming real-time telemetry packets (JSON and CSV formats) to the mobile client in `../Software module - mobile app/`

## Mobile App Protocol Reference
Default BLE GATT identifiers expected by the mobile application:
- **Service UUID**: `4fafc201-1fb5-459e-8fcc-c5c9c331914b`
- **Characteristic UUID**: `beb5483e-36e1-4688-b7f5-ea07361b26a8`
- **Device Name Prefix**: `MindTwin`
- **JSON Telemetry Payload**: `{"hr": 74.0, "spo2": 98.2, "eda": 3.4, "act": "Resting", "temp": 34.5, "bat": 86}`

> Note: Firmware source files will be placed in this directory as hardware integration deliverables are added.
