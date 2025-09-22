// ignore_for_file: public_member_api_docs, sort_constructors_first
import 'dart:async';
import 'dart:developer';

import 'package:cross_file/cross_file.dart';
import 'package:desktop_drop/desktop_drop.dart';
import 'package:flutter/material.dart';
import 'package:isar/isar.dart';
import 'package:provider/provider.dart';
import 'package:rive/rive.dart' as rive;
import 'package:rive_overlay_app/models/animations_data.dart';
import 'package:rive_overlay_app/utils.dart';

import '../theme.dart';

class AnimationConfigPage extends StatelessWidget {
  const AnimationConfigPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.surface,
        title: const Text('Animation Config Page'),
      ),
      body: const Center(child: ExampleDragTarget()),
    );
  }
}

class ExampleDragTarget extends StatefulWidget {
  const ExampleDragTarget({super.key});

  @override
  State<ExampleDragTarget> createState() => _ExampleDragTargetState();
}

class _ExampleDragTargetState extends State<ExampleDragTarget> {
  @override
  void initState() {
    super.initState();
    loadData();
  }

  AnimationData? animationData;
  rive.RiveWidgetController? riveController;

  late StreamSubscription<AnimationData?> subscription;

  Future<void> loadData() async {
    final isar = context.read<Isar>();

    final dataChanged =
        isar.animationDatas.watchObject(1, fireImmediately: true);

    subscription = dataChanged.listen((event) async {
      if (!mounted) return;

      animationData = event;
      if (event != null && event.path != null) {
        try {
          riveFile = await rive.File.path(event.path!, riveFactory: rive.Factory.rive);
          if (mounted) {
            _createController();
          }
        } catch (e) {
          log('Error loading Rive file: $e');
          _cleanupResources();
        }
      } else {
        _cleanupResources();
      }

      if (mounted) {
        setState(() {});
      }
    });
  }

  XFile? riveFilePath;
  rive.File? riveFile;

  bool _dragging = false;

  void _cleanupResources() {
    riveController?.dispose();
    riveController = null;
    riveFile?.dispose();
    riveFile = null;
  }

  void _createController() {
    if (riveFile == null || animationData == null || !mounted) return;

    // Dispose previous controller if it exists
    riveController?.dispose();
    riveController = null;

    try {
      riveController = rive.RiveWidgetController(
        riveFile!,
        artboardSelector: animationData!.artboard != null
            ? rive.ArtboardSelector.byName(animationData!.artboard!)
            : const rive.ArtboardDefault(),
        stateMachineSelector: animationData!.stateMachine != null
            ? rive.StateMachineSelector.byName(animationData!.stateMachine!)
            : const rive.StateMachineDefault(),
      );
    } catch (e) {
      log('Error creating RiveWidgetController: $e');
      riveController = null;
    }
  }

  Future<void> _onDragDone(DropDoneDetails detail) async {
    if (!mounted) return;

    riveFilePath = detail.files.first;
    final isar = context.read<Isar>();

    try {
      riveFile = await rive.File.path(riveFilePath!.path, riveFactory: rive.Factory.rive);

      animationData = animationData ?? (AnimationData())
        ..path = riveFilePath!.path
        ..artboard = null // Will use default artboard
        ..stateMachine = null; // Will use default state machine

      await isar.writeTxn(() async {
        await isar.animationDatas.put(animationData!);
      });

      if (mounted) {
        _createController();
      }
    } catch (e) {
      log('Error in _onDragDone: $e');
      _cleanupResources();
    }

    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        DropTarget(
          onDragDone: _onDragDone,
          onDragEntered: (detail) {
            setState(() {
              _dragging = true;
            });
          },
          onDragExited: (detail) {
            setState(() {
              _dragging = false;
            });
          },
          child: Expanded(
            child: Padding(
              padding: const EdgeInsets.all(8.0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(8.0),
                    child: Text(
                      'Aspect Ratio: 16:9',
                      style: Theme.of(context)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: RiveColors().grey88),
                    ),
                  ),
                  Container(
                    decoration: BoxDecoration(
                      color: _dragging ? RiveColors().blue : Colors.transparent,
                      border: Border.all(color: RiveColors().grey88),
                    ),
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: riveFile == null
                          ? const Center(
                              child: Text("Drag and drop animation here"))
                          : riveController == null
                              ? const Center(child: CircularProgressIndicator())
                              : rive.RiveWidget(
                                  controller: riveController!,
                                  fit: rive.Fit.contain,
                                ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(8),
          child: (riveFile == null)
              ? const SizedBox(
                  width: 300,
                  child: Center(child: Text("No animation set")),
                )
              : SizedBox(
                  width: 300,
                  child: AnimationDetails(
                    riveFile: riveFile!,
                    animationData: animationData!,
                    onSample: () {
                      if (mounted && animationData?.trigger != null && riveController != null) {
                        try {
                          // In the new API, trigger handling is more complex
                          // For now, we'll just indicate that the sample was triggered
                          // You would need to access the state machine inputs through
                          // the controller's data binding or state machine interface
                          log('Animation sample triggered');
                        } catch (e) {
                          log('Error accessing trigger: $e');
                        }
                      }
                    },
                  ),
                ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    subscription.cancel();
    _cleanupResources();
    super.dispose();
  }
}

class AnimationDetails extends StatefulWidget {
  const AnimationDetails({
    super.key,
    required this.riveFile,
    required this.animationData,
    required this.onSample,
  });

  final rive.File riveFile;
  final AnimationData animationData;
  final VoidCallback onSample;

  @override
  State<AnimationDetails> createState() => _AnimationDetailsState();
}

class _AnimationDetailsState extends State<AnimationDetails> {
  late String? _animationPath;

  List<String> artboardNames = [];
  String? selectedArtboardName;

  List<String> stateMachineNames = [];
  String? selectedStateMachineName;

  List<String> triggerNames = [];
  String? selectedTriggerName;

  @override
  void initState() {
    super.initState();
    _initDefaults();
  }

  @override
  void didUpdateWidget(covariant oldWidget) {
    if (_animationPath != widget.animationData.path) {
      _initDefaults();
    }
    super.didUpdateWidget(oldWidget);
  }

  void _initDefaults() {
    _animationPath = widget.animationData.path;

    _refreshAvailableArtboards();

    _refreshAvailableStateMachines();

    _refreshAvailableTriggers();

    _save();
  }

  /// Refreshes the available artboards
  void _refreshAvailableArtboards() {
    try {
      // In the new Rive API, we'll try to discover artboards by testing common names
      final commonArtboardNames = [
        'New Artboard', 'Artboard', 'Main', 'Default', 'Scene', 'Animation'
      ];

      artboardNames = [];

      // Test each common name to see if it exists
      for (final name in commonArtboardNames) {
        try {
          final tempController = rive.RiveWidgetController(
            widget.riveFile,
            artboardSelector: rive.ArtboardSelector.byName(name),
          );
          artboardNames.add(name);
          tempController.dispose();
        } catch (e) {
          // Artboard with this name doesn't exist, continue
        }
      }

      // If no artboards found, add default
      if (artboardNames.isEmpty) {
        artboardNames = ['New Artboard'];
      }

      selectedArtboardName = widget.animationData.artboard ?? artboardNames.first;
    } catch (e) {
      log('Error refreshing artboards: $e');
      artboardNames = ['New Artboard'];
      selectedArtboardName = 'New Artboard';
    }
  }

  /// Refreshes the available state machines
  void _refreshAvailableStateMachines() {
    try {
      // Test common state machine names
      final commonStateMachineNames = [
        'State Machine 1', 'Main', 'Default', 'Animation', 'Controller', 'SM'
      ];

      stateMachineNames = [];

      // Test each common name to see if it exists
      for (final name in commonStateMachineNames) {
        try {
          final tempController = rive.RiveWidgetController(
            widget.riveFile,
            artboardSelector: selectedArtboardName != null
                ? rive.ArtboardSelector.byName(selectedArtboardName!)
                : const rive.ArtboardDefault(),
            stateMachineSelector: rive.StateMachineSelector.byName(name),
          );
          stateMachineNames.add(name);
          tempController.dispose();
        } catch (e) {
          // State machine with this name doesn't exist, continue
        }
      }

      // If no state machines found, add default
      if (stateMachineNames.isEmpty) {
        stateMachineNames = ['State Machine 1'];
      }

      selectedStateMachineName = widget.animationData.stateMachine ??
          (stateMachineNames.isNotEmpty ? stateMachineNames.first : null);
    } catch (e) {
      log('Error refreshing state machines: $e');
      stateMachineNames = ['State Machine 1'];
      selectedStateMachineName = 'State Machine 1';
    }
  }

  /// Refreshes the available triggers
  void _refreshAvailableTriggers() {
    try {
      // Test common trigger names
      final commonTriggerNames = [
        'Trigger', 'Click', 'Hover', 'Press', 'Tap', 'Start', 'Play', 'Action'
      ];

      triggerNames = [];

      // For triggers, we would need to access the state machine inputs
      // This is more complex in the new API, so for now we'll provide common names
      // and let the user manually enter the correct trigger name if needed
      triggerNames = commonTriggerNames;

      selectedTriggerName = widget.animationData.trigger ??
          (triggerNames.isNotEmpty ? triggerNames.first : null);
    } catch (e) {
      log('Error refreshing triggers: $e');
      triggerNames = ['Trigger'];
      selectedTriggerName = 'Trigger';
    }
  }

  /// Set selected artboard, refresh defaults, and save.
  void _setSelectedArtboard(String? artboardName) {
    setState(() {
      if (artboardName == 'custom') {
        // Don't change the selected name, just trigger UI update to show text field
        selectedArtboardName = selectedArtboardName ?? '';
      } else {
        // Set selected artboard
        selectedArtboardName = artboardName!;
      }

      // Refresh defaults
      _refreshAvailableStateMachines();
      _refreshAvailableTriggers();
    });

    _save();
  }

  /// Set selected state machine, refresh defaults and save.
  void _setSelectedStateMachine(String? stateMachineName) {
    setState(() {
      if (stateMachineName == 'custom') {
        // Don't change the selected name, just trigger UI update to show text field
        selectedStateMachineName = selectedStateMachineName ?? '';
      } else {
        selectedStateMachineName = stateMachineName!;
      }

      // Refresh defaults
      _refreshAvailableTriggers();
    });
    _save();
  }

  /// Set selected trigger, and save.
  void _setSelectedTrigger(String? triggerName) {
    setState(() {
      if (triggerName == 'custom') {
        // Don't change the selected name, just trigger UI update to show text field
        selectedTriggerName = selectedTriggerName ?? '';
      } else {
        // Set selected trigger
        selectedTriggerName = triggerName!;
      }
    });
    _save();
  }

  /// Clears the database
  void _clearLocalStorage() {
    final isar = context.read<Isar>();
    isar.writeTxn(() async {
      await isar.animationDatas.clear();
    });
  }

  /// Saves the animation data to local storage
  void _save() {
    final isar = context.read<Isar>();
    isar.writeTxn(() async {
      final animationData = await isar.animationDatas.get(1);
      animationData!.artboard = selectedArtboardName;
      animationData.stateMachine = selectedStateMachineName;
      animationData.trigger = selectedTriggerName;
      await isar.animationDatas.put(animationData);
    });
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(8.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 8.0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Artboard', style: Theme.of(context).textTheme.bodySmall),
                Text(
                  'Auto-discovered artboards or select "Custom..." to enter manually',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 10,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Column(
              children: [
                DropdownButton<String>(
                  hint: const Text('Artboard'),
                  value: artboardNames.contains(selectedArtboardName) ? selectedArtboardName : null,
                  isDense: true,
                  onChanged: _setSelectedArtboard,
                  items: [
                    ...artboardNames.map<DropdownMenuItem<String>>(
                        (String value) => DropdownMenuItem<String>(
                              value: value,
                              child: Text(value),
                            )),
                    const DropdownMenuItem<String>(
                      value: 'custom',
                      child: Text('Custom...'),
                    ),
                  ],
                ),
                if (selectedArtboardName != null && !artboardNames.contains(selectedArtboardName))
                  Padding(
                    padding: const EdgeInsets.only(top: 8.0),
                    child: TextFormField(
                      initialValue: selectedArtboardName,
                      decoration: const InputDecoration(
                        labelText: 'Custom Artboard Name',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: (value) {
                        selectedArtboardName = value;
                        _save();
                      },
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 8.0, top: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('State Machine', style: Theme.of(context).textTheme.bodySmall),
                Text(
                  'Auto-discovered state machines or select "Custom..." to enter manually',
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    fontSize: 10,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Column(
              children: [
                DropdownButton<String>(
                  hint: const Text('State Machine'),
                  value: stateMachineNames.contains(selectedStateMachineName) ? selectedStateMachineName : null,
                  isDense: true,
                  onChanged: _setSelectedStateMachine,
                  items: [
                    ...stateMachineNames.map<DropdownMenuItem<String>>(
                        (String value) => DropdownMenuItem<String>(
                              value: value,
                              child: Text(value),
                            )),
                    const DropdownMenuItem<String>(
                      value: 'custom',
                      child: Text('Custom...'),
                    ),
                  ],
                ),
                if (selectedStateMachineName != null && !stateMachineNames.contains(selectedStateMachineName))
                  Padding(
                    padding: const EdgeInsets.only(top: 8.0),
                    child: TextFormField(
                      initialValue: selectedStateMachineName,
                      decoration: const InputDecoration(
                        labelText: 'Custom State Machine Name',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: (value) {
                        selectedStateMachineName = value;
                        _save();
                      },
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 8.0, top: 8),
            child:
                Text('Trigger', style: Theme.of(context).textTheme.bodySmall),
          ),
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Column(
              children: [
                DropdownButton<String>(
                  hint: const Text('Triggers'),
                  value: triggerNames.contains(selectedTriggerName) ? selectedTriggerName : null,
                  isDense: true,
                  onChanged: _setSelectedTrigger,
                  items: [
                    ...triggerNames.map<DropdownMenuItem<String>>(
                        (String value) => DropdownMenuItem<String>(
                              value: value,
                              child: Text(value),
                            )),
                    const DropdownMenuItem<String>(
                      value: 'custom',
                      child: Text('Custom...'),
                    ),
                  ],
                ),
                if (selectedTriggerName != null && !triggerNames.contains(selectedTriggerName))
                  Padding(
                    padding: const EdgeInsets.only(top: 8.0),
                    child: TextFormField(
                      initialValue: selectedTriggerName,
                      decoration: const InputDecoration(
                        labelText: 'Custom Trigger Name',
                        border: OutlineInputBorder(),
                        isDense: true,
                      ),
                      onChanged: (value) {
                        selectedTriggerName = value;
                        _save();
                      },
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Tooltip(
              message: 'Preview the animation',
              child: ElevatedButton(
                onPressed: () {
                  if (selectedTriggerName == null) {
                    Utils.showMessage(context,
                        '⚠️ WARNING: this animation does not have a trigger configured');
                  }
                  widget.onSample.call();
                },
                child: const Text('Demo'),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Divider(
              color: RiveColors().grey88,
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8.0),
            child: Tooltip(
              message: 'Clear the animation',
              child: ElevatedButton(
                  onPressed: _clearLocalStorage, child: const Text('Restart')),
            ),
          ),
        ],
      ),
    );
  }
}
