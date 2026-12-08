import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_strings.dart';
import '../../../../core/utils/date_formatter.dart';
import '../../../../core/widgets/custom_button.dart';
import '../../../../core/widgets/custom_text_field.dart';
import '../../../../core/widgets/icy_neumorphic_surface.dart';
import '../../../../core/widgets/responsive_action_buttons.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../../core/widgets/wellness_card.dart';
import '../../../../providers/app_providers.dart';
import '../widgets/device_list_tile.dart';
import '../widgets/live_telemetry_chart.dart';
import '../widgets/sensor_gauge_card.dart';

class WearableScanScreen extends ConsumerStatefulWidget {
  const WearableScanScreen({super.key});

  @override
  ConsumerState<WearableScanScreen> createState() => _WearableScanScreenState();
}

class _WearableScanScreenState extends ConsumerState<WearableScanScreen> {
  String? _connectingDeviceId;

  @override
  void initState() {
    super.initState();
    // Auto start scan when screen opens
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(wearableProvider.notifier).startScan();
    });
  }

  void _showBleConfigDialog() async {
    final repo = ref.read(wearableRepositoryProvider);
    final serviceUuid = await repo.getServiceUuid();
    final charUuid = await repo.getCharacteristicUuid();
    final prefix = await repo.getDeviceNamePrefix();

    final serviceCtrl = TextEditingController(text: serviceUuid);
    final charCtrl = TextEditingController(text: charUuid);
    final prefixCtrl = TextEditingController(text: prefix);

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Configure ESP32 BLE Protocol'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Update GATT Service and Characteristic UUIDs to match your specific ESP32 firmware build.',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
              ),
              const SizedBox(height: 16),
              CustomTextField(
                controller: serviceCtrl,
                label: 'Service UUID',
              ),
              const SizedBox(height: 12),
              CustomTextField(
                controller: charCtrl,
                label: 'Characteristic UUID',
              ),
              const SizedBox(height: 12),
              CustomTextField(
                controller: prefixCtrl,
                label: 'Device Name Filter Prefix',
              ),
            ],
          ),
        ),
        actions: [
          ResponsiveDialogActions(
            actions: [
              ResponsiveActionButtonSpec(
                label: 'Cancel',
                variant: ResponsiveButtonVariant.text,
                onPressed: () => ctx.pop(),
              ),
              ResponsiveActionButtonSpec(
                label: 'Save',
                variant: ResponsiveButtonVariant.primary,
                onPressed: () async {
                  await repo.setServiceUuid(serviceCtrl.text.trim());
                  await repo.setCharacteristicUuid(charCtrl.text.trim());
                  await repo.setDeviceNamePrefix(prefixCtrl.text.trim());
                  if (ctx.mounted) ctx.pop();
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('BLE Protocol settings saved.'),
                      ),
                    );
                  }
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(wearableProvider);
    final p = IcyNeumorphicPalette(
      Theme.of(context).brightness == Brightness.dark,
    );
    final isDark = p.isDark;
    final reading = state.latestReading;

    final demoMode = ref.watch(demoModeProvider);
    final isLive = state.isConnected && !state.isDemoActive;
    final isSimulated =
        demoMode && (reading?.isSimulated == true || state.isDemoActive);
    final canPop = Navigator.of(context).canPop();

    return Scaffold(
      backgroundColor: p.canvasMid,
      appBar: AppBar(
        backgroundColor: p.canvasMid.withValues(alpha: 0.92),
        surfaceTintColor: Colors.transparent,
        title: const Text('ESP32 Wearable Device'),
        leading: canPop
            ? IconButton(
                icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
                onPressed: () => context.pop(),
              )
            : null,
        automaticallyImplyLeading: canPop,
        actions: [
          IconButton(
            icon: Icon(Icons.tune_rounded, color: p.accentBlue),
            tooltip: 'BLE Protocol Settings',
            onPressed: _showBleConfigDialog,
          ),
        ],
      ),
      body: IcyNeumorphicBackdrop(
        child: SafeArea(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(
              horizontal: MediaQuery.sizeOf(context).width < 360 ? 14 : 20,
              vertical: 16,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 720),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
              // Connection Status Overview Banner
              WellnessCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: double.infinity,
                      child: Wrap(
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          Text(
                            'Hardware Status',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              color: isDark
                                  ? AppColors.darkTextPrimary
                                  : AppColors.textPrimary,
                            ),
                          ),
                          if (isLive)
                            StatusBadge.success(AppStrings.liveDeviceBadge)
                          else if (isSimulated)
                            StatusBadge.demo(AppStrings.demoModeBadge)
                          else
                            StatusBadge.warning('Ready to Pair'),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      state.isConnected
                          ? (isLive
                              ? 'Active connection to ${state.connectedDevice?.name ?? "ESP32 Wearable"}'
                              : 'Connected in Demo Mode with simulated telemetry generator')
                          : demoMode
                              ? 'Demo Mode active. Scan to connect simulated ESP32 or real BLE hardware.'
                              : 'No wearable connected. Turn on Bluetooth and tap Scan to pair your ESP32 band.',
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                        height: 1.4,
                      ),
                    ),
                    if (state.errorMessage != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        state.errorMessage!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.errorRed,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 20),
              // Live Telemetry Grid
              Text(
                'Live Telemetry & Sensors',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: isDark ? AppColors.darkTextPrimary : AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 12),
              LayoutBuilder(
                builder: (context, constraints) {
                  final isCompactCard = constraints.maxWidth < 340;
                  final hrCard = SensorGaugeCard(
                    label: 'Heart Rate',
                    value: reading?.heartRate != null
                        ? '${reading!.heartRate!.toInt()}'
                        : '--',
                    unit: 'bpm',
                    sensorSource: 'MAX30102',
                    icon: Icons.favorite_rounded,
                    color: const Color(0xFFEF4444),
                    compact: isCompactCard,
                  );
                  final spo2Card = SensorGaugeCard(
                    label: 'Blood Oxygen',
                    value: reading?.spo2 != null
                        ? reading!.spo2!.toStringAsFixed(1)
                        : '--',
                    unit: '%',
                    sensorSource: 'MAX30102',
                    icon: Icons.air_rounded,
                    color: const Color(0xFF3B82F6),
                    compact: isCompactCard,
                  );
                  final edaCard = SensorGaugeCard(
                    label: 'Electrodermal (EDA)',
                    value: reading?.eda != null
                        ? reading!.eda!.toStringAsFixed(2)
                        : '--',
                    unit: 'µS',
                    sensorSource: 'GSR Sensor',
                    icon: Icons.waves_rounded,
                    color: AppColors.accentMintDark,
                    compact: isCompactCard,
                  );
                  final tempCard = SensorGaugeCard(
                    label: 'Skin Temperature',
                    value: reading?.skinTemperature != null
                        ? reading!.skinTemperature!.toStringAsFixed(1)
                        : '--',
                    unit: '°C',
                    sensorSource: 'Thermal Sensor',
                    icon: Icons.thermostat_rounded,
                    color: AppColors.warningOrange,
                    compact: isCompactCard,
                  );

                  if (constraints.maxWidth < 250) {
                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        hrCard,
                        const SizedBox(height: 12),
                        spo2Card,
                        const SizedBox(height: 12),
                        edaCard,
                        const SizedBox(height: 12),
                        tempCard,
                      ],
                    );
                  }

                  final cardGap = isCompactCard ? 10.0 : 12.0;
                  return Column(
                    children: [
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: hrCard),
                            SizedBox(width: cardGap),
                            Expanded(child: spo2Card),
                          ],
                        ),
                      ),
                      SizedBox(height: cardGap),
                      IntrinsicHeight(
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Expanded(child: edaCard),
                            SizedBox(width: cardGap),
                            Expanded(child: tempCard),
                          ],
                        ),
                      ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 16),
              // PPG Pulse rhythm visualizer
              WellnessCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    LayoutBuilder(
                      builder: (context, ppgConstraints) {
                        final packetText =
                            'Last packet: ${reading != null ? DateFormatter.timeAgo(reading.timestamp) : "No packet"}';
                        final stackHeader = ppgConstraints.maxWidth < 290 ||
                            MediaQuery.textScalerOf(context).scale(1.0) > 1.15;

                        final titleWidget = Text(
                          'PPG Rhythm Stream',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            color: isDark
                                ? AppColors.darkTextPrimary
                                : AppColors.textPrimary,
                          ),
                        );
                        final packetWidget = Text(
                          packetText,
                          textAlign:
                              stackHeader ? TextAlign.left : TextAlign.right,
                          style: const TextStyle(
                            fontSize: 11,
                            color: AppColors.textMuted,
                          ),
                        );

                        if (stackHeader) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              titleWidget,
                              const SizedBox(height: 2),
                              packetWidget,
                            ],
                          );
                        }

                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            Expanded(child: titleWidget),
                            const SizedBox(width: 8),
                            packetWidget,
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    if (reading != null && reading.heartRate != null)
                      LiveTelemetryChart(
                        currentHr: reading.heartRate!,
                      )
                    else
                      Container(
                        height: 110,
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
                          color: isDark
                              ? AppColors.darkSurface
                              : AppColors.background,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          demoMode
                              ? 'Tap Scan & connect Demo ESP32 to stream PPG waveform.'
                              : 'Waiting for live ESP32 BLE connection — no simulated telemetry while Demo Mode is off.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              // Discovered Nearby BLE Devices
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(
                    child: Text(
                      'Nearby Bluetooth Devices',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: isDark
                            ? AppColors.darkTextPrimary
                            : AppColors.textPrimary,
                      ),
                    ),
                  ),
                  if (state.isScanning) ...[
                    const SizedBox(width: 8),
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 12),
              if (state.discoveredDevices.isEmpty)
                const WellnessCard(
                  padding: EdgeInsets.all(24),
                  child: Center(
                    child: Column(
                      children: [
                        Icon(Icons.bluetooth_searching_rounded,
                            size: 40, color: AppColors.textMuted),
                        SizedBox(height: 8),
                        Text(
                          'No devices found yet. Tap Scan below.',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
              else
                ...state.discoveredDevices.map((d) {
                  final isThisConnected =
                      state.isConnected && state.connectedDevice?.id == d.id;
                  final isThisConnecting = _connectingDeviceId == d.id;

                  return DeviceListTile(
                    device: d,
                    isConnected: isThisConnected,
                    isConnecting: isThisConnecting,
                    onConnect: () async {
                      setState(() => _connectingDeviceId = d.id);
                      try {
                        await ref.read(wearableProvider.notifier).connect(d);
                      } catch (e) {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Failed to connect: $e'),
                              backgroundColor: AppColors.errorRed,
                            ),
                          );
                        }
                      } finally {
                        if (mounted) setState(() => _connectingDeviceId = null);
                      }
                    },
                    onDisconnect: () {
                      ref.read(wearableProvider.notifier).disconnect();
                    },
                  );
                }),
              const SizedBox(height: 20),
              CustomButton(
                text: state.isScanning ? 'Scanning for ESP32...' : 'Scan for BLE Devices',
                isLoading: state.isScanning,
                icon: Icons.bluetooth_searching_rounded,
                onPressed: () {
                  ref.read(wearableProvider.notifier).startScan();
                },
              ),
              const SizedBox(height: 28),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

