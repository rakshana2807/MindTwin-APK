// Blink: the DevKit's own blue LED on GPIO2, and an LED you wire yourself.
//
// GPIO2 is the LED on an ESP32 DevKit V1, and it is also a strapping pin, so
// it is high at boot on some boards and low on others. It settles as soon as
// pinMode runs.

#include <Wire.h>
#include "MAX30105.h"
#include "heartRate.h"
#include <math.h>

// BLE Libraries
#include <BLEDevice.h>
#include <BLEServer.h>
#include <BLEUtils.h>
#include <BLE2902.h>

// Sensor pins
#define GSR_PIN 34
#define MOTOR_PIN 25
#define TEST_PIN 26

// I2C addresses
#define TEMP_ADDR 0x49
#define MPU_ADDR 0x68

// BLE UUIDs
#define SERVICE_UUID "4fafc201-1fb5-459e-8fcc-c5c9c331914b"

#define CHARACTERISTIC_UUID "beb5483e-36e1-4688-b7f5-ea07361b26a8"

MAX30105 heartSensor;

// BLE objects
BLEServer *pServer = NULL;
BLECharacteristic *pCharacteristic = NULL;

bool deviceConnected = false;

// Sensor status
bool heartReady = false;
bool tempReady = false;
bool mpuReady = false;

// Baseline variables
float baselineGSR = 0;
float baselineBPM = 0;

float gsrTotal = 0;
float bpmTotal = 0;

int sampleCount = 0;
int bpmSampleCount = 0;

float currentBPM = 0;
unsigned long lastBeat = 0;

bool newBeat = false;

// --------------------------------
// BLE CALLBACKS
// --------------------------------

class MyServerCallbacks : public BLEServerCallbacks {

  void onConnect(BLEServer *server) override {
    deviceConnected = true;
    Serial.println("Mobile Connected");
  }

  void onDisconnect(BLEServer *server) override {
    deviceConnected = false;
    Serial.println("Mobile Disconnected");
    BLEDevice::startAdvertising();
    Serial.println("BLE Advertising Restarted");
  }
};

// --------------------------------
// I2C REGISTER READING
// --------------------------------

int readRegister16(byte address, byte reg) {

  Wire.beginTransmission(address);
  Wire.write(reg);

  if (Wire.endTransmission(false) != 0) {
    return -1;
  }

  Wire.requestFrom(address, (byte)2);

  if (Wire.available() < 2) {
    return -1;
  }

  byte msb = Wire.read();
  byte lsb = Wire.read();

  return (int16_t)((msb << 8) | lsb);
}

// --------------------------------
// MAX30205 TEMPERATURE
// --------------------------------

float readBodyTemperature() {

  int raw = readRegister16(TEMP_ADDR, 0x00);

  if (raw == -1) {
    return -999;
  }

  return (int16_t)raw / 256.0;
}

// --------------------------------
// MPU6050 MOVEMENT
// --------------------------------

float readMovement() {

  int ax = readRegister16(MPU_ADDR, 0x3B);
  int ay = readRegister16(MPU_ADDR, 0x3D);
  int az = readRegister16(MPU_ADDR, 0x3F);

  if (ax == -1 || ay == -1 || az == -1) {
    return -1;
  }

  float x = ax / 16384.0;
  float y = ay / 16384.0;
  float z = az / 16384.0;

  return sqrt(x * x + y * y + z * z);
}

// --------------------------------
// BLE INITIALIZATION
// --------------------------------

void startBLE() {

  BLEDevice::init("MindTwin_Band");

  pServer = BLEDevice::createServer();

  pServer->setCallbacks(new MyServerCallbacks());

  BLEService *pService =
    pServer->createService(SERVICE_UUID);

  pCharacteristic = pService->createCharacteristic(
    CHARACTERISTIC_UUID,
    BLECharacteristic::PROPERTY_READ |
    BLECharacteristic::PROPERTY_NOTIFY
  );

  pCharacteristic->addDescriptor(new BLE2902());

  pCharacteristic->setValue("MindTwin Ready");

  pService->start();

  BLEAdvertising *pAdvertising =
    BLEDevice::getAdvertising();

  pAdvertising->addServiceUUID(SERVICE_UUID);

  BLEDevice::startAdvertising();

  Serial.println("BLE Started");
  Serial.println("Device Name: MindTwin_Band");
}

// --------------------------------
// SEND SENSOR DATA THROUGH BLE
// --------------------------------

void sendBLEData(
  int gsrValue,
  float temperature,
  float movement
) {

  if (!deviceConnected) {
    return;
  }

  String payload = "{";

  payload += "\"heart_rate\":";

  if (currentBPM > 0) {
    payload += String(currentBPM, 1);
  } else {
    payload += "null";
  }

  payload += ",\"gsr_adc\":";
  payload += String(gsrValue);

  payload += ",\"temperature\":";

  if (temperature > -100) {
    payload += String(temperature, 2);
  } else {
    payload += "null";
  }

  payload += ",\"movement\":";

  if (movement >= 0) {
    payload += String(movement, 2);
  } else {
    payload += "null";
  }

  payload += "}";

  pCharacteristic->setValue(payload.c_str());
  pCharacteristic->notify();

  Serial.println("BLE DATA SENT");
  Serial.println(payload);
}

// --------------------------------
// SETUP
// --------------------------------

void setup() {

  Serial.begin(115200);

  Wire.begin(21, 22);

  pinMode(GSR_PIN, INPUT);
  pinMode(MOTOR_PIN, OUTPUT);
  pinMode(TEST_PIN, INPUT);

  digitalWrite(MOTOR_PIN, LOW);

  Serial.println();
  Serial.println("================================");
  Serial.println("     MINDTWIN AI STARTING");
  Serial.println("================================");

  // MAX30102 DETECTION

  heartReady = heartSensor.begin(
    Wire, I2C_SPEED_STANDARD
  );

  if (heartReady) {

    heartSensor.setup();
    heartSensor.setPulseAmplitudeIR(0x1F);

    Serial.println("MAX30102: DETECTED");

  } else {

    Serial.println("MAX30102: NOT DETECTED");
  }

  // MPU6050 DETECTION

  Wire.beginTransmission(MPU_ADDR);
  Wire.write(0x6B);
  Wire.write(0x00);

  mpuReady = (Wire.endTransmission() == 0);

  Serial.print("MPU6050: ");
  Serial.println(mpuReady ? "DETECTED" : "NOT DETECTED");

  // MAX30205 DETECTION

  Wire.beginTransmission(TEMP_ADDR);

  tempReady = (Wire.endTransmission() == 0);

  Serial.print("MAX30205: ");
  Serial.println(tempReady ? "DETECTED" : "NOT DETECTED");

  // BLE START

  startBLE();

  Serial.println("--------------------------------");
  Serial.println("Sensor setup completed.");
  Serial.println("Keep still for baseline learning.");
  Serial.println("--------------------------------");
}

// --------------------------------
// MAIN LOOP
// --------------------------------

void loop() {

  newBeat = false;

  // GSR READING

  int gsrValue = analogRead(GSR_PIN);

  Serial.print("GSR ADC: ");
  Serial.println(gsrValue);

  // TEST SWITCH

  int testValue = digitalRead(TEST_PIN);

  Serial.print("Switch Value: ");
  Serial.println(testValue);

  // HEART RATE READING

  if (heartReady) {

    long irValue = heartSensor.getIR();

    Serial.print("IR Value: ");
    Serial.println(irValue);

    if (checkForBeat(irValue)) {

      unsigned long now = millis();

      if (lastBeat > 0) {

        float bpm = 60000.0 / (now - lastBeat);

        if (bpm >= 40 && bpm <= 200) {

          currentBPM = bpm;
          newBeat = true;

          Serial.print("BPM: ");
          Serial.println(currentBPM);
        }
      }

      lastBeat = now;
    }
  }

  // TEMPERATURE

  float temperature = -999;

  if (tempReady) {

    temperature = readBodyTemperature();

    Serial.print("Temperature: ");

    if (temperature > -100) {
      Serial.print(temperature, 2);
      Serial.println(" C");
    } else {
      Serial.println("READ ERROR");
    }
  }

  // MOVEMENT

  float movement = -1;

  if (mpuReady) {

    movement = readMovement();

    Serial.print("Movement: ");
    Serial.println(movement);
  }

  // --------------------------------
  // PERSONAL BASELINE LEARNING
  // --------------------------------

  if (sampleCount < 30) {

    gsrTotal += gsrValue;

    if (newBeat && currentBPM > 0) {

      bpmTotal += currentBPM;
      bpmSampleCount++;
    }

    sampleCount++;

    Serial.print("Baseline Samples: ");
    Serial.print(sampleCount);
    Serial.println("/30");

    if (sampleCount == 30) {

      baselineGSR = gsrTotal / 30.0;

      if (bpmSampleCount > 0) {

        baselineBPM =
          bpmTotal / bpmSampleCount;

      } else {

        baselineBPM = 0;
      }

      Serial.println();
      Serial.println("BASELINE LEARNING COMPLETED");

      Serial.print("Baseline GSR ADC: ");
      Serial.println(baselineGSR);

      Serial.print("Baseline BPM: ");

      if (baselineBPM > 0) {
        Serial.println(baselineBPM);
      } else {
        Serial.println("Not available");
      }
    }

    delay(1000);
    return;
  }

  // --------------------------------
  // BASELINE COMPARISON
  // --------------------------------

  float gsrChange = 0;
  float bpmChange = 0;

  if (baselineGSR > 0) {

    gsrChange =
      fabs(gsrValue - baselineGSR) /
      baselineGSR * 100.0;
  }

  if (baselineBPM > 0 && currentBPM > 0) {

    bpmChange =
      fabs(currentBPM - baselineBPM) /
      baselineBPM * 100.0;
  }

  // --------------------------------
  // WELLNESS REPORT
  // --------------------------------

  Serial.println();
  Serial.println("===== MINDTWIN WELLNESS REPORT =====");

  Serial.print("Heart Rate: ");

  if (currentBPM > 0) {
    Serial.print(currentBPM);
    Serial.println(" BPM");
  } else {
    Serial.println("Reading unavailable");
  }

  Serial.print("GSR ADC: ");
  Serial.println(gsrValue);

  Serial.print("Temperature: ");

  if (temperature > -100) {
    Serial.print(temperature);
    Serial.println(" C");
  } else {
    Serial.println("Reading unavailable");
  }

  Serial.print("Movement: ");
  Serial.println(movement);

  Serial.print("GSR Change: ");
  Serial.print(gsrChange);
  Serial.println("%");

  Serial.print("BPM Change: ");
  Serial.print(bpmChange);
  Serial.println("%");

  Serial.println();
  Serial.println("WELLNESS OBSERVATION:");

  if (
    gsrChange < 20 &&
    (baselineBPM == 0 ||
     currentBPM == 0 ||
     bpmChange < 20)
  ) {

    Serial.println("Signals are close to personal baseline.");

  } else {

    Serial.println("Some signals changed from baseline.");
    Serial.println("Continue monitoring and take a comfortable break if needed.");
  }

  Serial.println("====================================");

  // --------------------------------
  // SEND BLE DATA
  // --------------------------------

  sendBLEData(
    gsrValue,
    temperature,
    movement
  );

  delay(2000);
}