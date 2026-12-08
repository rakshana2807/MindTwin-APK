class SensorData {
  final double? heartRate; // bpm (MAX30102)
  final double? spo2; // percentage (MAX30102)
  final double? eda; // Electrodermal activity / GSR in micro-Siemens
  final String? activity; // Movement state from MPU6050 (e.g. Sedentary, Walking, Active)
  final int? steps; // Cumulative steps from accelerometer
  final double? skinTemperature; // Celsius
  final DateTime timestamp;
  final bool isSimulated; // MUST be true for demo data, false for live hardware
  final int? batteryPercent; // Optional battery indicator if supported

  const SensorData({
    this.heartRate,
    this.spo2,
    this.eda,
    this.activity,
    this.steps,
    this.skinTemperature,
    required this.timestamp,
    this.isSimulated = false,
    this.batteryPercent,
  });

  SensorData copyWith({
    double? heartRate,
    double? spo2,
    double? eda,
    String? activity,
    int? steps,
    double? skinTemperature,
    DateTime? timestamp,
    bool? isSimulated,
    int? batteryPercent,
  }) {
    return SensorData(
      heartRate: heartRate ?? this.heartRate,
      spo2: spo2 ?? this.spo2,
      eda: eda ?? this.eda,
      activity: activity ?? this.activity,
      steps: steps ?? this.steps,
      skinTemperature: skinTemperature ?? this.skinTemperature,
      timestamp: timestamp ?? this.timestamp,
      isSimulated: isSimulated ?? this.isSimulated,
      batteryPercent: batteryPercent ?? this.batteryPercent,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'heartRate': heartRate,
      'spo2': spo2,
      'eda': eda,
      'activity': activity,
      'steps': steps,
      'skinTemperature': skinTemperature,
      'timestamp': timestamp.toIso8601String(),
      'isSimulated': isSimulated,
      'batteryPercent': batteryPercent,
    };
  }

  factory SensorData.fromMap(Map<String, dynamic> map) {
    return SensorData(
      heartRate: (map['heartRate'] as num?)?.toDouble(),
      spo2: (map['spo2'] as num?)?.toDouble(),
      eda: (map['eda'] as num?)?.toDouble(),
      activity: map['activity'] as String?,
      steps: (map['steps'] as num?)?.toInt(),
      skinTemperature: (map['skinTemperature'] as num?)?.toDouble(),
      timestamp: map['timestamp'] != null
          ? DateTime.tryParse(map['timestamp']) ?? DateTime.now()
          : DateTime.now(),
      isSimulated: map['isSimulated'] ?? false,
      batteryPercent: (map['batteryPercent'] as num?)?.toInt(),
    );
  }

  /// Safe parser for incoming ESP32 BLE packet bytes or JSON string:
  /// Expected JSON or CSV format:
  /// {"hr": 74, "spo2": 98.2, "eda": 3.8, "act": "Resting", "temp": 34.2, "bat": 88}
  /// OR comma-delimited: "74,98.2,3.8,Resting,34.2,88"
  factory SensorData.fromBlePayload(String payload) {
    try {
      final clean = payload.trim();
      if (clean.startsWith('{') && clean.endsWith('}')) {
        // Simple manual key-value extraction for robustness without throwing
        double? hr;
        double? sp;
        double? eda;
        double? temp;
        int? bat;
        String? act;

        final hrMatch = RegExp(r'"hr"\s*:\s*([0-9.]+)').firstMatch(clean);
        if (hrMatch != null) hr = double.tryParse(hrMatch.group(1)!);

        final spMatch = RegExp(r'"spo2"\s*:\s*([0-9.]+)').firstMatch(clean);
        if (spMatch != null) sp = double.tryParse(spMatch.group(1)!);

        final edaMatch = RegExp(r'"eda"\s*:\s*([0-9.]+)').firstMatch(clean);
        if (edaMatch != null) eda = double.tryParse(edaMatch.group(1)!);

        final tempMatch = RegExp(r'"temp"\s*:\s*([0-9.]+)').firstMatch(clean);
        if (tempMatch != null) temp = double.tryParse(tempMatch.group(1)!);

        final batMatch = RegExp(r'"bat"\s*:\s*([0-9]+)').firstMatch(clean);
        if (batMatch != null) bat = int.tryParse(batMatch.group(1)!);

        final actMatch = RegExp(r'"act"\s*:\s*"([^"]+)"').firstMatch(clean);
        if (actMatch != null) act = actMatch.group(1);

        return SensorData(
          heartRate: hr,
          spo2: sp,
          eda: eda,
          activity: act ?? 'Stationary',
          skinTemperature: temp,
          batteryPercent: bat,
          timestamp: DateTime.now(),
          isSimulated: false, // Live received data
        );
      } else if (clean.contains(',')) {
        final parts = clean.split(',');
        return SensorData(
          heartRate: parts.isNotEmpty ? double.tryParse(parts[0].trim()) : null,
          spo2: parts.length > 1 ? double.tryParse(parts[1].trim()) : null,
          eda: parts.length > 2 ? double.tryParse(parts[2].trim()) : null,
          activity: parts.length > 3 ? parts[3].trim() : null,
          skinTemperature: parts.length > 4 ? double.tryParse(parts[4].trim()) : null,
          batteryPercent: parts.length > 5 ? int.tryParse(parts[5].trim()) : null,
          timestamp: DateTime.now(),
          isSimulated: false,
        );
      }
    } catch (_) {}

    return SensorData(
      timestamp: DateTime.now(),
      isSimulated: false,
    );
  }

  /// Clearly marked realistic simulated sensor readings for Demo Mode
  static SensorData simulatedDemoReading() {
    return SensorData(
      heartRate: 72.0,
      spo2: 98.4,
      eda: 3.4,
      activity: 'Calm & Resting',
      steps: 4280,
      skinTemperature: 34.5,
      batteryPercent: 86,
      timestamp: DateTime.now(),
      isSimulated: true,
    );
  }
}

