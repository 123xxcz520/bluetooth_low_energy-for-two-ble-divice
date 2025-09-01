import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:bluetooth_low_energy/bluetooth_low_energy.dart';

void main() {
  runApp(MyApp());
}

class MyApp extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BLE Scanner',
      theme: ThemeData(primarySwatch: Colors.blue),
      home: BLEHomePage(),
    );
  }
}

class BLEHomePage extends StatefulWidget {
  @override
  _BLEHomePageState createState() => _BLEHomePageState();
}

class _BLEHomePageState extends State<BLEHomePage> {
  final CentralManager _manager = CentralManager();
  final List<DiscoveredEventArgs> _devices = [];
  final Map<String, Peripheral> _connected = {};

  late StreamSubscription _stateSub;
  late StreamSubscription _discoveredSub;

  bool _scanning = false;

  @override
  void initState() {
    super.initState();

    // BLE 状态监听
    _stateSub = _manager.stateChanged.listen((event) async {
      if (event.state == BluetoothLowEnergyState.unauthorized &&
          Platform.isAndroid) {
        await _manager.authorize();
      }
    });

    // 设备发现监听
    _discoveredSub = _manager.discovered.listen((event) {
      final peripheral = event.peripheral;
      if (!_devices.any((d) => d.peripheral == peripheral)) {
        setState(() {
          _devices.add(event);
        });
      }
    });
  }

  Future<void> startScan() async {
    if (_scanning) return; // 已经在扫描，直接返回
    _devices.clear();
    _scanning = true;
    try {
      await _manager.startDiscovery();
    } catch (e) {
      if (e.toString().contains('InProgress')) {
        print('扫描已经在进行中，忽略');
      } else {
        rethrow;
      }
    }
  }

  Future<void> stopScan() async {
    if (!_scanning) return;
    try {
      await _manager.stopDiscovery();
    } catch (e) {
      print('停止扫描异常: $e');
    } finally {
      _scanning = false;
      setState(() {}); // 更新按钮状态
    }
  }

  Future<void> connectDevice(Peripheral device) async {
    try {
      await _manager.connect(device);
      setState(() {
        _connected[device.uuid.toString()] = device;
      });
    } catch (e) {
      print('连接异常: $e');
    }
  }

  Future<void> disconnectDevice(Peripheral device) async {
    try {
      await _manager.disconnect(device);
      setState(() {
        _connected.remove(device.uuid.toString());
      });
    } catch (e) {
      print('断开异常: $e');
    }
  }

  @override
  void dispose() {
    _stateSub.cancel();
    _discoveredSub.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('BLE Scanner')),
      body: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              ElevatedButton(
                onPressed: _scanning ? null : startScan,
                child: Text('开始扫描'),
              ),
              SizedBox(width: 20),
              ElevatedButton(
                onPressed: _scanning ? stopScan : null,
                child: Text('停止扫描'),
              ),
            ],
          ),
          Expanded(
            child: ListView.builder(
              itemCount: _devices.length,
              itemBuilder: (context, index) {
                final eventArgs = _devices[index];
                final device = eventArgs.peripheral;
                final name =
                    eventArgs.advertisement.name ?? device.uuid.toString();
                final isConnected =
                    _connected.containsKey(device.uuid.toString());

                return ListTile(
                  title: Text(name),
                  subtitle: Text(device.uuid.toString()),
                  trailing: ElevatedButton(
                    onPressed: () async {
                      if (isConnected) {
                        await disconnectDevice(device);
                      } else {
                        await connectDevice(device);
                      }
                    },
                    child: Text(isConnected ? '断开' : '连接'),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
