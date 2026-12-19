import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:uuid/uuid.dart';
import '../../../core/helper/pmit_batch_helper.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/utils/toast_utils.dart';
import '../../../data/models/event_model.dart';
import '../../../data/providers/providers.dart';
import '../../../widgets/common_widgets.dart';

class AdminEventFormScreen extends ConsumerStatefulWidget {
  final EventModel? event;

  const AdminEventFormScreen({super.key, this.event});

  @override
  ConsumerState<AdminEventFormScreen> createState() =>
      _AdminEventFormScreenState();
}

class _AdminEventFormScreenState extends ConsumerState<AdminEventFormScreen> {
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _locCtrl = TextEditingController();
  final _alumniFeeCtrl = TextEditingController();
  final _bkashCtrl = TextEditingController();
  final _maxGuestsCtrl = TextEditingController();
  final _guestFeeCtrl = TextEditingController();
  final _freeAgeCtrl = TextEditingController();

  late DateTime _eventDate;
  late DateTime _regStart;
  late DateTime _regEnd;

  bool _isAllBatches = true;
  final Set<String> _selectedBatches = {};

  bool _isPaid = false;
  bool _allowGuests = false;
  bool _hasFreeAgeLimit = true;
  final List<EventFormFieldDef> _formFields = [];

  bool _saving = false;

  bool get _isEditing => widget.event != null;

  @override
  void initState() {
    super.initState();
    final e = widget.event;
    final now = DateTime.now();

    if (e != null) {
      _titleCtrl.text = e.title;
      _descCtrl.text = e.description;
      _locCtrl.text = e.location ?? '';
      _eventDate = e.eventDate.toLocal();
      _regStart = e.registrationStart.toLocal();
      _regEnd = e.registrationEnd.toLocal();
      _isAllBatches = e.isAllBatches;
      _selectedBatches.addAll(e.allowedBatches);
      _isPaid = e.isPaid;
      _alumniFeeCtrl.text = e.alumniFee > 0 ? e.alumniFee.toStringAsFixed(0) : '';
      _bkashCtrl.text = e.bkashNumber ?? '';
      _allowGuests = e.allowGuests;
      _maxGuestsCtrl.text = e.maxGuests > 0 ? '${e.maxGuests}' : '2';
      _guestFeeCtrl.text = e.guestFee > 0 ? e.guestFee.toStringAsFixed(0) : '';
      _hasFreeAgeLimit = e.freeGuestAgeLimit != null;
      _freeAgeCtrl.text = e.freeGuestAgeLimit != null
          ? '${e.freeGuestAgeLimit}'
          : '5';
      _formFields.addAll(e.formFields);
    } else {
      _eventDate = DateTime(now.year, now.month, now.day + 14, 10, 0);
      _regStart = DateTime(now.year, now.month, now.day, 9, 0);
      _regEnd = DateTime(now.year, now.month, now.day + 12, 23, 59);
      _maxGuestsCtrl.text = '2';
      _freeAgeCtrl.text = '5';
    }
    _guestFeeCtrl.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _locCtrl.dispose();
    _alumniFeeCtrl.dispose();
    _bkashCtrl.dispose();
    _maxGuestsCtrl.dispose();
    _guestFeeCtrl.dispose();
    _freeAgeCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDateTime({
    required DateTime current,
    required ValueChanged<DateTime> onPicked,
  }) async {
    final date = await showDatePicker(
      context: context,
      initialDate: current,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (date == null || !mounted) return;

    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(current),
    );
    if (!mounted) return;

    final combined = DateTime(
      date.year,
      date.month,
      date.day,
      time?.hour ?? current.hour,
      time?.minute ?? current.minute,
    );
    onPicked(combined);
  }

  Future<void> _openFieldEditor({EventFormFieldDef? existing, int? index}) async {
    final labelCtrl = TextEditingController(text: existing?.label ?? '');
    final optionsCtrl = TextEditingController(
      text: existing != null && existing.options.isNotEmpty
          ? existing.options.join(', ')
          : '',
    );
    var type = existing?.type ?? EventFieldType.text;
    var requiredField = existing?.required ?? true;

    final result = await showDialog<EventFormFieldDef>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) {
          final needsOptions =
              type == EventFieldType.dropdown ||
              type == EventFieldType.checkbox;
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
            title: Text(
              existing == null ? 'Add Custom Field' : 'Edit Custom Field',
              style: T.h3,
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppTextField(
                    label: 'Field Label *',
                    hint: 'e.g. T-Shirt Size',
                    controller: labelCtrl,
                  ),
                  const SizedBox(height: 14),
                  Text('INPUT TYPE', style: T.label),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<EventFieldType>(
                    value: type,
                    decoration: _dropDeco(),
                    items: EventFieldType.values
                        .map(
                          (t) => DropdownMenuItem(
                            value: t,
                            child: Text(t.displayName, style: T.b2),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setDialogState(() => type = v);
                    },
                  ),
                  if (needsOptions) ...[
                    const SizedBox(height: 14),
                    AppTextField(
                      label: type == EventFieldType.dropdown
                          ? 'Options (comma separated) *'
                          : 'Options (optional, comma separated)',
                      hint: 'e.g. S, M, L, XL, XXL',
                      controller: optionsCtrl,
                      maxLines: 2,
                      helperText: type == EventFieldType.checkbox
                          ? 'Leave blank for a single Yes/No checkbox'
                          : null,
                    ),
                  ],
                  const SizedBox(height: 10),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Required field', style: T.t2),
                    value: requiredField,
                    activeColor: AppColors.primary,
                    onChanged: (v) =>
                        setDialogState(() => requiredField = v),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: Text(
                  'Cancel',
                  style: T.b2.copyWith(color: AppColors.textMuted),
                ),
              ),
              ElevatedButton(
                onPressed: () {
                  final lbl = labelCtrl.text.trim();
                  if (lbl.isEmpty) {
                    AppToast.error('Please enter a field label.');
                    return;
                  }
                  final parsedOpts = optionsCtrl.text
                      .split(',')
                      .map((s) => s.trim())
                      .where((s) => s.isNotEmpty)
                      .toList();
                  if (type == EventFieldType.dropdown && parsedOpts.isEmpty) {
                    AppToast.error('Dropdown fields need at least one option.');
                    return;
                  }
                  Navigator.pop(
                    ctx,
                    EventFormFieldDef(
                      id: existing?.id ?? const Uuid().v4(),
                      label: lbl,
                      type: type,
                      options: needsOptions ? parsedOpts : const [],
                      required: requiredField,
                    ),
                  );
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                child: Text(existing == null ? 'Add' : 'Save'),
              ),
            ],
          );
        },
      ),
    );

    if (result != null && mounted) {
      setState(() {
        if (index != null) {
          _formFields[index] = result;
        } else {
          _formFields.add(result);
        }
      });
    }
  }

  Future<void> _save() async {
    final title = _titleCtrl.text.trim();
    if (title.isEmpty) {
      AppToast.error('Please enter an event title.');
      return;
    }
    if (!_regEnd.isAfter(_regStart)) {
      AppToast.error('Registration closing time must be after start time.');
      return;
    }
    if (!_isAllBatches && _selectedBatches.isEmpty) {
      AppToast.error('Select at least one eligible batch.');
      return;
    }

    double alumniFee = 0;
    if (_isPaid) {
      alumniFee = double.tryParse(_alumniFeeCtrl.text.trim()) ?? -1;
      if (alumniFee <= 0) {
        AppToast.error('Enter a valid fee amount (> 0 BDT) for a paid event.');
        return;
      }
    }

    int maxGuests = 0;
    double guestFee = 0;
    int? freeAge;
    if (_allowGuests) {
      maxGuests = int.tryParse(_maxGuestsCtrl.text.trim()) ?? 0;
      if (maxGuests <= 0) {
        AppToast.error('Max guests must be at least 1.');
        return;
      }
      guestFee = double.tryParse(_guestFeeCtrl.text.trim()) ?? 0;
      if (guestFee < 0) {
        AppToast.error('Guest fee cannot be negative.');
        return;
      }
      if (_hasFreeAgeLimit) {
        freeAge = int.tryParse(_freeAgeCtrl.text.trim());
        if (freeAge == null || freeAge < 0) {
          AppToast.error('Enter a valid free-age threshold.');
          return;
        }
      }
    }

    final needsBkash = (_isPaid && alumniFee > 0) || (_allowGuests && guestFee > 0);
    final bkash = _bkashCtrl.text.trim();
    if (needsBkash && bkash.isEmpty) {
      AppToast.error('Please enter a bKash payment number.');
      return;
    }

    final admin = ref.read(meProvider);
    if (admin == null) return;

    final sortedBatches = _selectedBatches.toList()
      ..sort((a, b) => PmitBatchHelper.batches.indexOf(a).compareTo(
            PmitBatchHelper.batches.indexOf(b),
          ));

    final model = EventModel(
      id: widget.event?.id ?? '',
      title: title,
      description: _descCtrl.text.trim(),
      location: _locCtrl.text.trim().isEmpty ? null : _locCtrl.text.trim(),
      eventDate: _eventDate,
      registrationStart: _regStart,
      registrationEnd: _regEnd,
      isAllBatches: _isAllBatches,
      allowedBatches: sortedBatches,
      isPaid: _isPaid,
      alumniFee: alumniFee,
      bkashNumber: needsBkash ? bkash : null,
      allowGuests: _allowGuests,
      maxGuests: maxGuests,
      guestFee: guestFee,
      freeGuestAgeLimit: _allowGuests ? freeAge : null,
      formFields: _formFields,
      createdBy: widget.event?.createdBy ?? admin.id,
      createdAt: widget.event?.createdAt ?? DateTime.now(),
      updatedAt: DateTime.now(),
    );

    setState(() => _saving = true);
    try {
      final repo = ref.read(eventRepoProvider);
      if (_isEditing) {
        await repo.updateEvent(model);
        if (mounted) AppToast.success('Event updated successfully!');
      } else {
        await repo.createEvent(model, admin.id);
        if (mounted) AppToast.success('Event created successfully!');
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        AppToast.error('Failed to save event: $e');
      }
    }
  }

  InputDecoration _dropDeco() => InputDecoration(
    filled: true,
    fillColor: AppColors.inputFill,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: AppColors.border),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(12),
      borderSide: const BorderSide(color: AppColors.border),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final needsBkash =
        _isPaid ||
        (_allowGuests &&
            (double.tryParse(_guestFeeCtrl.text.trim()) ?? 0) > 0);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.surface,
        leading: IconButton(
          icon: const Icon(
            Icons.arrow_back_ios_rounded,
            color: AppColors.primary,
            size: 20,
          ),
          onPressed: () => Navigator.pop(context),
        ),
        title: Text(_isEditing ? 'Edit Event' : 'Create Event', style: T.h3),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1),
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            // 1. Basic Details & Schedule
            _FormSection(
              icon: Icons.event_note_rounded,
              title: 'Basic Details & Deadlines',
              children: [
                AppTextField(
                  label: 'Event Title *',
                  hint: 'e.g. PMIT Annual Get-Together 2026',
                  controller: _titleCtrl,
                ),
                const SizedBox(height: 14),
                AppTextField(
                  label: 'Description',
                  hint: 'Describe the event, perks, schedule...',
                  controller: _descCtrl,
                  maxLines: 3,
                ),
                const SizedBox(height: 14),
                AppTextField(
                  label: 'Venue / Location (Optional)',
                  hint: 'e.g. Jahangirnagar University Campus',
                  controller: _locCtrl,
                ),
                const SizedBox(height: 14),
                _DateTimeTile(
                  label: 'Event Date & Time *',
                  value: _eventDate,
                  onTap: () => _pickDateTime(
                    current: _eventDate,
                    onPicked: (d) => setState(() => _eventDate = d),
                  ),
                ),
                const SizedBox(height: 10),
                _DateTimeTile(
                  label: 'Registration Start *',
                  value: _regStart,
                  onTap: () => _pickDateTime(
                    current: _regStart,
                    onPicked: (d) => setState(() => _regStart = d),
                  ),
                ),
                const SizedBox(height: 10),
                _DateTimeTile(
                  label: 'Registration Closing Deadline *',
                  value: _regEnd,
                  onTap: () => _pickDateTime(
                    current: _regEnd,
                    onPicked: (d) => setState(() => _regEnd = d),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),

            // 2. Batch Eligibility
            _FormSection(
              icon: Icons.groups_rounded,
              title: 'Batch Eligibility',
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Open to all PMIT batches', style: T.t2),
                  subtitle: Text(
                    _isAllBatches
                        ? 'Every approved alumnus can register'
                        : 'Only selected batches below can register',
                    style: T.caption,
                  ),
                  value: _isAllBatches,
                  activeColor: AppColors.primary,
                  onChanged: (v) => setState(() => _isAllBatches = v),
                ),
                if (!_isAllBatches) ...[
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Select Eligible Batches (${_selectedBatches.length})',
                        style: T.label,
                      ),
                      if (_selectedBatches.isNotEmpty)
                        TextButton(
                          onPressed: () =>
                              setState(() => _selectedBatches.clear()),
                          child: const Text('Clear all'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: PmitBatchHelper.batches.map((b) {
                      final selected = _selectedBatches.contains(b);
                      return FilterChip(
                        label: Text(b),
                        selected: selected,
                        selectedColor: AppColors.primaryTint,
                        checkmarkColor: AppColors.primary,
                        labelStyle: T.caption.copyWith(
                          color: selected
                              ? AppColors.primary
                              : AppColors.textDark,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w500,
                        ),
                        onSelected: (val) {
                          setState(() {
                            if (val) {
                              _selectedBatches.add(b);
                            } else {
                              _selectedBatches.remove(b);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 14),

            // 3. Payment Settings
            _FormSection(
              icon: Icons.payments_outlined,
              title: 'Payment Settings',
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Paid Event', style: T.t2),
                  subtitle: Text(
                    _isPaid
                        ? 'Alumni pay a registration fee via bKash'
                        : 'Free registration for alumni',
                    style: T.caption,
                  ),
                  value: _isPaid,
                  activeColor: AppColors.primary,
                  onChanged: (v) => setState(() => _isPaid = v),
                ),
                if (_isPaid) ...[
                  const SizedBox(height: 10),
                  AppTextField(
                    label: 'Fee Per Alumnus (BDT) *',
                    hint: 'e.g. 500',
                    controller: _alumniFeeCtrl,
                    keyboardType: TextInputType.number,
                  ),
                ],
                if (needsBkash) ...[
                  const SizedBox(height: 14),
                  AppTextField(
                    label: 'bKash Payment Number *',
                    hint: 'e.g. 01XXXXXXXXX',
                    controller: _bkashCtrl,
                    keyboardType: TextInputType.phone,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 14),

            // 4. Guest Rules & Age Conditions
            _FormSection(
              icon: Icons.family_restroom_rounded,
              title: 'Guest Rules & Age Conditions',
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text('Allow Alumni to Bring Guests', style: T.t2),
                  value: _allowGuests,
                  activeColor: AppColors.primary,
                  onChanged: (v) => setState(() => _allowGuests = v),
                ),
                if (_allowGuests) ...[
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: AppTextField(
                          label: 'Max Guests *',
                          hint: 'e.g. 2',
                          controller: _maxGuestsCtrl,
                          keyboardType: TextInputType.number,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: AppTextField(
                          label: 'Fee Per Guest (BDT)',
                          hint: 'e.g. 300',
                          controller: _guestFeeCtrl,
                          keyboardType: TextInputType.number,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Free for Young Children', style: T.t2),
                    subtitle: Text(
                      'Guests strictly younger than the age threshold attend free',
                      style: T.caption,
                    ),
                    value: _hasFreeAgeLimit,
                    activeColor: AppColors.primary,
                    onChanged: (v) => setState(() => _hasFreeAgeLimit = v),
                  ),
                  if (_hasFreeAgeLimit) ...[
                    const SizedBox(height: 8),
                    AppTextField(
                      label: 'Free Below Age (Years) *',
                      hint: 'e.g. 5 (ages 0–4 attend free)',
                      controller: _freeAgeCtrl,
                      keyboardType: TextInputType.number,
                    ),
                  ],
                ],
              ],
            ),
            const SizedBox(height: 14),

            // 5. Dynamic Registration Form Builder
            _FormSection(
              icon: Icons.dynamic_form_rounded,
              title: 'Dynamic Registration Form',
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.primaryFaint,
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.info_outline_rounded,
                        color: AppColors.primary,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Name, Batch, Roll ID, and an optional "Additional Note" field are automatically included on every form.',
                          style: T.caption,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (_formFields.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'No custom fields added yet (e.g. T-Shirt Size, Food Choice).',
                      style: T.caption,
                    ),
                  )
                else
                  ...List.generate(_formFields.length, (i) {
                    final f = _formFields[i];
                    return Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AppColors.background,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Flexible(
                                      child: Text(f.label, style: T.t2),
                                    ),
                                    if (f.required)
                                      Text(
                                        ' *',
                                        style: T.t2.copyWith(color: AppColors.error),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  f.options.isNotEmpty
                                      ? '${f.type.displayName} · ${f.options.join(', ')}'
                                      : f.type.displayName,
                                  style: T.caption,
                                ),
                              ],
                            ),
                          ),
                          if (i > 0)
                            IconButton(
                              tooltip: 'Move up',
                              icon: const Icon(Icons.arrow_upward_rounded, size: 18),
                              onPressed: () {
                                setState(() {
                                  final item = _formFields.removeAt(i);
                                  _formFields.insert(i - 1, item);
                                });
                              },
                            ),
                          IconButton(
                            tooltip: 'Edit field',
                            icon: const Icon(
                              Icons.edit_outlined,
                              size: 18,
                              color: AppColors.primary,
                            ),
                            onPressed: () =>
                                _openFieldEditor(existing: f, index: i),
                          ),
                          IconButton(
                            tooltip: 'Remove field',
                            icon: const Icon(
                              Icons.delete_outline_rounded,
                              size: 18,
                              color: AppColors.error,
                            ),
                            onPressed: () =>
                                setState(() => _formFields.removeAt(i)),
                          ),
                        ],
                      ),
                    );
                  }),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => _openFieldEditor(),
                  icon: const Icon(Icons.add_rounded, size: 18),
                  label: const Text('Add Custom Field'),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.primary,
                    side: const BorderSide(color: AppColors.primary),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 22),

            AppButton(
              label: _isEditing ? 'Save Event Changes' : 'Publish Event',
              icon: Icons.check_circle_outline_rounded,
              onPressed: _save,
              loading: _saving,
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class _FormSection extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<Widget> children;

  const _FormSection({
    required this.icon,
    required this.title,
    required this.children,
  });

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(16),
      border: Border.all(color: AppColors.border),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(icon, size: 18, color: AppColors.primary),
            const SizedBox(width: 8),
            Text(title, style: T.t2),
          ],
        ),
        const SizedBox(height: 10),
        const Divider(height: 1),
        const SizedBox(height: 12),
        ...children,
      ],
    ),
  );
}

class _DateTimeTile extends StatelessWidget {
  final String label;
  final DateTime value;
  final VoidCallback onTap;

  const _DateTimeTile({
    required this.label,
    required this.value,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final formatted = DateFormat('EEE, MMM d, yyyy · h:mm a').format(value);
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: AppColors.inputFill,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.border),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.calendar_today_rounded,
              color: AppColors.primary,
              size: 18,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: T.caption),
                  const SizedBox(height: 2),
                  Text(formatted, style: T.t2),
                ],
              ),
            ),
            const Icon(Icons.edit_calendar_rounded, color: AppColors.textMuted, size: 18),
          ],
        ),
      ),
    );
  }
}
