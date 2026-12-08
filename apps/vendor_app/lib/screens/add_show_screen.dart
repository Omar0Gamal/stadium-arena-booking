import 'package:arena_core/arena_core.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../cubits/add_show_cubit.dart';

class AddShowScreen extends StatelessWidget {
  const AddShowScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider<AddShowCubit>(
      create: (ctx) => AddShowCubit(
        showRepository: ctx.read<ShowRepository>(),
      ),
      child: const _AddShowForm(),
    );
  }
}

class _AddShowForm extends StatefulWidget {
  const _AddShowForm();

  @override
  State<_AddShowForm> createState() => _AddShowFormState();
}

class _AddShowFormState extends State<_AddShowForm> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();

  static const List<TimeSlotInput> _presetSlots = [
    TimeSlotInput(label: '10:00 AM Matinee', time24h: '10:00'),
    TimeSlotInput(label: '2:00 PM Afternoon', time24h: '14:00'),
    TimeSlotInput(label: '7:00 PM Main Event', time24h: '19:00'),
  ];

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  Future<void> _showImageSourceSheet(AddShowCubit cubit) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );

    if (source != null) {
      await cubit.pickImage(source);
    }
  }

  Future<void> _pickShowDate(AddShowCubit cubit) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final now = DateTime.now();
    final current = cubit.state.showDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: current.isBefore(now) ? now : current,
      firstDate: DateTime(now.year, now.month, now.day),
      lastDate: DateTime(now.year + 2),
    );
    if (picked != null) {
      cubit.setShowDate(picked);
    }
  }

  Future<void> _addCustomTimeSlot(AddShowCubit cubit) async {
    FocusManager.instance.primaryFocus?.unfocus();
    final pickedTime = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 19, minute: 0),
    );
    if (pickedTime == null || !mounted) return;

    final formattedTime = pickedTime.format(context);
    final time24h =
        '${pickedTime.hour.toString().padLeft(2, '0')}:${pickedTime.minute.toString().padLeft(2, '0')}';

    final labelController = TextEditingController();
    final customTag = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Time slot ($formattedTime)'),
        content: TextField(
          controller: labelController,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Session label (optional)',
            hintText: 'e.g. Matinee, Finals',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(null),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(labelController.text.trim()),
            child: const Text('Add'),
          ),
        ],
      ),
    );
    labelController.dispose();

    if (customTag == null || !mounted) return;
    final fullLabel =
        customTag.isEmpty ? formattedTime : '$formattedTime $customTag';

    final error = cubit.addSlot(
      TimeSlotInput(label: fullLabel, time24h: time24h),
    );
    if (error != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error)),
      );
    }
  }

  Future<void> _handleSubmit(AddShowCubit cubit) async {
    FocusManager.instance.primaryFocus?.unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    await cubit.submitShow(
      title: _titleController.text,
      description: _descriptionController.text,
    );
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<AddShowCubit, AddShowState>(
      listenWhen: (previous, current) =>
          current.createdShowId != null &&
          previous.createdShowId != current.createdShowId,
      listener: (context, state) {
        HapticFeedback.mediumImpact();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Show added')),
        );
        Navigator.of(context).pop();
      },
      builder: (context, state) {
        final cubit = context.read<AddShowCubit>();
        final dateText = DateFormat.yMMMMd().format(state.showDate);

        return GestureDetector(
          onTap: () => FocusManager.instance.primaryFocus?.unfocus(),
          child: Scaffold(
            appBar: AppBar(
              title: const Text(
                'Add Show',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            body: SafeArea(
              child: Form(
                key: _formKey,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
                  children: [
                    GestureDetector(
                      onTap: state.isProcessingImage
                          ? null
                          : () => _showImageSourceSheet(cubit),
                      child: Container(
                        height: 185,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFD1D5DB)),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: state.isProcessingImage
                            ? const Center(child: CircularProgressIndicator())
                            : state.imagePreviewBytes != null
                                ? Stack(
                                    fit: StackFit.expand,
                                    children: [
                                      Image.memory(
                                        state.imagePreviewBytes!,
                                        fit: BoxFit.cover,
                                      ),
                                      Positioned(
                                        right: 10,
                                        bottom: 10,
                                        child: FilledButton.tonalIcon(
                                          onPressed: () =>
                                              _showImageSourceSheet(cubit),
                                          icon:
                                              const Icon(Icons.edit, size: 16),
                                          label: const Text('Change'),
                                        ),
                                      ),
                                    ],
                                  )
                                : const Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.add_photo_alternate_outlined,
                                        size: 38,
                                        color: Color(0xFF6B7280),
                                      ),
                                      SizedBox(height: 8),
                                      Text(
                                        'Add cover photo',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      SizedBox(height: 2),
                                      Text(
                                        'Gallery or Camera',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFF6B7280),
                                        ),
                                      ),
                                    ],
                                  ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: _titleController,
                      textCapitalization: TextCapitalization.words,
                      textInputAction: TextInputAction.next,
                      decoration: const InputDecoration(
                        labelText: 'Title',
                        hintText: 'Show or tournament name',
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Enter a show title'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: _descriptionController,
                      maxLines: 3,
                      textCapitalization: TextCapitalization.sentences,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        hintText: 'Details about the show or match',
                        alignLabelWithHint: true,
                      ),
                      validator: (v) => (v == null || v.trim().isEmpty)
                          ? 'Enter a description'
                          : null,
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: () => _pickShowDate(cubit),
                            borderRadius: BorderRadius.circular(10),
                            child: InputDecorator(
                              decoration: const InputDecoration(
                                labelText: 'Show Date',
                                prefixIcon: Icon(
                                  Icons.calendar_today_outlined,
                                  size: 18,
                                ),
                              ),
                              child: Text(
                                dateText,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: InputDecorator(
                            decoration: const InputDecoration(
                              labelText: 'Seats',
                              prefixIcon: Icon(
                                Icons.event_seat_outlined,
                                size: 18,
                              ),
                            ),
                            child: const Text(
                              '${ArenaConstants.totalSeats} (fixed)',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Time Slots (${state.slots.length}/${ArenaConstants.maxTimeSlots})',
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        TextButton.icon(
                          onPressed: state.canAddMoreSlots
                              ? () => _addCustomTimeSlot(cubit)
                              : null,
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('Custom time'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: _presetSlots.map((preset) {
                        final alreadyAdded = state.slots
                            .any((s) => s.time24h == preset.time24h);
                        return ActionChip(
                          avatar: Icon(
                            alreadyAdded ? Icons.check : Icons.add,
                            size: 16,
                          ),
                          label: Text(preset.label),
                          onPressed: alreadyAdded || !state.canAddMoreSlots
                              ? null
                              : () {
                                  final err = cubit.addSlot(preset);
                                  if (err != null && mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(content: Text(err)),
                                    );
                                  }
                                },
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 12),
                    if (state.slots.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF3F4F6),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text(
                          'Pick 1 to 5 time slots above or add a custom time.',
                          style: TextStyle(
                            fontSize: 13,
                            color: Color(0xFF4B5563),
                          ),
                        ),
                      )
                    else
                      Card(
                        child: Column(
                          children: [
                            for (var i = 0; i < state.slots.length; i++) ...[
                              if (i > 0) const Divider(height: 1),
                              ListTile(
                                key: ValueKey<String>(state.slots[i].time24h),
                                dense: true,
                                leading: const Icon(Icons.schedule, size: 20),
                                title: Text(
                                  state.slots[i].label,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                subtitle: const Text(
                                  '${ArenaConstants.totalSeats} seats',
                                ),
                                trailing: IconButton(
                                  tooltip: 'Remove',
                                  icon: const Icon(Icons.close, size: 18),
                                  onPressed: () => cubit.removeSlotAt(i),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    if (state.errorMessage != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.errorContainer,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          state.errorMessage!,
                          style: TextStyle(
                            color:
                                Theme.of(context).colorScheme.onErrorContainer,
                          ),
                        ),
                      ),
                    ],
                    const SizedBox(height: 22),
                    FilledButton(
                      onPressed: state.isSubmitting || state.isProcessingImage
                          ? null
                          : () => _handleSubmit(cubit),
                      child: state.isSubmitting
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text(
                              'Save Show',
                              style: TextStyle(fontWeight: FontWeight.w600),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
