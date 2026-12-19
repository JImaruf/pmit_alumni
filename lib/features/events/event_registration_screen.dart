import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/utils/toast_utils.dart';
import '../../data/models/event_model.dart';
import '../../data/models/user_model.dart';
import '../../data/providers/providers.dart';
import '../../widgets/common_widgets.dart';

class _GuestDraft {
  final TextEditingController nameCtrl = TextEditingController();
  final TextEditingController ageCtrl = TextEditingController();

  void dispose() {
    nameCtrl.dispose();
    ageCtrl.dispose();
  }
}

class EventRegistrationScreen extends ConsumerStatefulWidget {
  final EventModel event;
  final UserModel me;

  const EventRegistrationScreen({
    super.key,
    required this.event,
    required this.me,
  });

  @override
  ConsumerState<EventRegistrationScreen> createState() =>
      _EventRegistrationScreenState();
}

class _EventRegistrationScreenState
    extends ConsumerState<EventRegistrationScreen> {
  final Map<String, TextEditingController> _textCtrls = {};
  final Map<String, String?> _dropdownValues = {};
  final Map<String, bool> _checkboxSingle = {};
  final Map<String, Set<String>> _checkboxMulti = {};

  final List<_GuestDraft> _guests = [];
  final _noteCtrl = TextEditingController();
  final _trxCtrl = TextEditingController();

  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    for (final f in widget.event.formFields) {
      switch (f.type) {
        case EventFieldType.text:
        case EventFieldType.number:
          _textCtrls[f.id] = TextEditingController();
          break;
        case EventFieldType.dropdown:
          _dropdownValues[f.id] = null;
          break;
        case EventFieldType.checkbox:
          if (f.options.isEmpty) {
            _checkboxSingle[f.id] = false;
          } else {
            _checkboxMulti[f.id] = <String>{};
          }
          break;
      }
    }
  }

  @override
  void dispose() {
    for (final c in _textCtrls.values) {
      c.dispose();
    }
    for (final g in _guests) {
      g.dispose();
    }
    _noteCtrl.dispose();
    _trxCtrl.dispose();
    super.dispose();
  }

  void _addGuest() {
    if (_guests.length >= widget.event.maxGuests) return;
    final draft = _GuestDraft();
    draft.ageCtrl.addListener(() => setState(() {}));
    setState(() => _guests.add(draft));
  }

  void _removeGuest(int index) {
    final removed = _guests.removeAt(index);
    removed.dispose();
    setState(() {});
  }

  List<int?> get _parsedGuestAges => _guests
      .map((g) => int.tryParse(g.ageCtrl.text.trim()))
      .toList();

  double get _liveTotalFee {
    final ages = _parsedGuestAges.whereType<int>().where((a) => a >= 0).toList();
    return widget.event.calculateTotalFee(ages);
  }

  int get _freeGuestCount {
    final ages = _parsedGuestAges.whereType<int>().where((a) => a >= 0);
    return ages.where((a) => widget.event.feeForGuest(a) == 0).length;
  }

  int get _paidGuestCount {
    final ages = _parsedGuestAges.whereType<int>().where((a) => a >= 0);
    return ages.where((a) => widget.event.feeForGuest(a) > 0).length;
  }

  Future<void> _submit() async {
    final event = widget.event;

    // 1. Validate custom fields
    final answers = <String, EventFormAnswer>{};
    for (final f in event.formFields) {
      switch (f.type) {
        case EventFieldType.text:
        case EventFieldType.number:
          final val = _textCtrls[f.id]?.text.trim() ?? '';
          if (f.required && val.isEmpty) {
            AppToast.error('Please fill in "${f.label}".');
            return;
          }
          if (f.type == EventFieldType.number &&
              val.isNotEmpty &&
              num.tryParse(val) == null) {
            AppToast.error('Please enter a valid number for "${f.label}".');
            return;
          }
          answers[f.id] = EventFormAnswer(
            fieldId: f.id,
            label: f.label,
            type: f.type,
            value: val,
          );
          break;

        case EventFieldType.dropdown:
          final val = _dropdownValues[f.id];
          if (f.required && (val == null || val.isEmpty)) {
            AppToast.error('Please select an option for "${f.label}".');
            return;
          }
          answers[f.id] = EventFormAnswer(
            fieldId: f.id,
            label: f.label,
            type: f.type,
            value: val,
          );
          break;

        case EventFieldType.checkbox:
          if (f.options.isEmpty) {
            final checked = _checkboxSingle[f.id] ?? false;
            if (f.required && !checked) {
              AppToast.error('Please check "${f.label}".');
              return;
            }
            answers[f.id] = EventFormAnswer(
              fieldId: f.id,
              label: f.label,
              type: f.type,
              value: checked,
            );
          } else {
            final selected = _checkboxMulti[f.id]?.toList() ?? [];
            if (f.required && selected.isEmpty) {
              AppToast.error('Select at least one option for "${f.label}".');
              return;
            }
            answers[f.id] = EventFormAnswer(
              fieldId: f.id,
              label: f.label,
              type: f.type,
              value: selected,
            );
          }
          break;
      }
    }

    // 2. Validate guests
    final guestInputs = <({String name, int age})>[];
    for (int i = 0; i < _guests.length; i++) {
      final name = _guests[i].nameCtrl.text.trim();
      final age = int.tryParse(_guests[i].ageCtrl.text.trim());
      if (name.isEmpty) {
        AppToast.error('Please enter name for Guest ${i + 1}.');
        return;
      }
      if (age == null || age < 0 || age > 120) {
        AppToast.error('Please enter a valid age for Guest ${i + 1}.');
        return;
      }
      guestInputs.add((name: name, age: age));
    }

    // 3. Validate payment TrxID if total fee > 0
    final totalFee = event.calculateTotalFee(
      guestInputs.map((g) => g.age).toList(),
    );
    final trx = _trxCtrl.text.trim();
    if (totalFee > 0 && trx.isEmpty) {
      AppToast.error('Please enter your bKash Transaction ID (TrxID).');
      return;
    }

    setState(() => _submitting = true);
    try {
      await ref.read(eventRepoProvider).submitRegistration(
            event: event,
            user: widget.me,
            guestInputs: guestInputs,
            answers: answers,
            additionalNote: _noteCtrl.text.trim(),
            bkashTrxId: trx,
          );
      if (!mounted) return;
      ref.invalidate(myEventRegistrationsProvider(widget.me.id));
      AppToast.success(
        totalFee > 0
            ? 'Registration submitted! Payment pending verification.'
            : 'Successfully registered for ${event.title}!',
      );
      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      setState(() => _submitting = false);
      AppToast.error(e.toString().replaceFirst('Exception: ', ''));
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
    final event = widget.event;
    final me = widget.me;
    final totalFee = _liveTotalFee;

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
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Event Registration', style: T.h3),
            Text(
              event.title,
              style: T.caption,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        bottom: const PreferredSize(
          preferredSize: Size.fromHeight(1),
          child: Divider(height: 1),
        ),
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Participant Info Card (auto-filled)
              _Card(
                icon: Icons.badge_rounded,
                title: 'Participant Details',
                children: [
                  Row(
                    children: [
                      AvatarWidget(
                        initials: me.initials,
                        color: me.color,
                        size: 44,
                        imageUrl: me.avatarUrl,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(me.name, style: T.t2),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                BatchPill(batch: me.batch),
                                if (me.rollId != null &&
                                    me.rollId!.isNotEmpty) ...[
                                  const SizedBox(width: 8),
                                  Text('Roll: ${me.rollId}', style: T.caption),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Dynamic Form Fields
              if (event.formFields.isNotEmpty) ...[
                _Card(
                  icon: Icons.dynamic_form_rounded,
                  title: 'Event Details Form',
                  children: event.formFields.map((f) {
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: _buildDynamicField(f),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
              ],

              // Guests Section
              if (event.allowGuests) ...[
                _Card(
                  icon: Icons.group_add_rounded,
                  title: 'Guests (Max ${event.maxGuests})',
                  children: [
                    if (event.freeGuestAgeLimit != null)
                      Container(
                        margin: const EdgeInsets.only(bottom: 12),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.green.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              Icons.child_care_rounded,
                              color: Colors.green.shade700,
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Guests under ${event.freeGuestAgeLimit} years old attend FREE! '
                                '${event.guestFee > 0 ? "Other guests: ${event.guestFee.toStringAsFixed(0)} BDT each." : "Guests are free."}',
                                style: T.caption.copyWith(
                                  color: Colors.green.shade800,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    if (_guests.isEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: Text(
                          'No guests added. Tap below if you are bringing anyone.',
                          style: T.caption,
                        ),
                      )
                    else
                      ...List.generate(_guests.length, (i) {
                        final g = _guests[i];
                        final age = int.tryParse(g.ageCtrl.text.trim());
                        final isValidAge = age != null && age >= 0;
                        final guestFee =
                            isValidAge ? event.feeForGuest(age) : null;
                        final isFree = guestFee == 0;

                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.background,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.border),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Row(
                                    children: [
                                      Text('Guest ${i + 1}', style: T.t2),
                                      if (guestFee != null) ...[
                                        const SizedBox(width: 8),
                                        Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 8,
                                            vertical: 2,
                                          ),
                                          decoration: BoxDecoration(
                                            color: isFree
                                                ? Colors.green.shade50
                                                : AppColors.goldLight,
                                            borderRadius:
                                                BorderRadius.circular(12),
                                          ),
                                          child: Text(
                                            isFree
                                                ? 'Free'
                                                : '${guestFee.toStringAsFixed(0)} BDT',
                                            style: T.caption.copyWith(
                                              color: isFree
                                                  ? Colors.green.shade700
                                                  : AppColors.goldDark,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  IconButton(
                                    onPressed: () => _removeGuest(i),
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      size: 18,
                                      color: AppColors.error,
                                    ),
                                    padding: EdgeInsets.zero,
                                    constraints: const BoxConstraints(),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Expanded(
                                    flex: 3,
                                    child: AppTextField(
                                      label: 'Guest Name *',
                                      hint: 'Full name',
                                      controller: g.nameCtrl,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    flex: 2,
                                    child: AppTextField(
                                      label: 'Age *',
                                      hint: 'Years',
                                      controller: g.ageCtrl,
                                      keyboardType: TextInputType.number,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      }),
                    if (_guests.length < event.maxGuests)
                      OutlinedButton.icon(
                        onPressed: _addGuest,
                        icon: const Icon(Icons.person_add_alt_1_rounded, size: 18),
                        label: Text(
                          'Add Guest (${_guests.length}/${event.maxGuests})',
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          side: const BorderSide(color: AppColors.primary),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
              ],

              // Built-in Additional Note (always present on every form)
              _Card(
                icon: Icons.sticky_note_2_outlined,
                title: 'Additional Note (Optional)',
                children: [
                  TextField(
                    controller: _noteCtrl,
                    minLines: 2,
                    maxLines: 4,
                    textCapitalization: TextCapitalization.sentences,
                    style: T.b2.copyWith(color: AppColors.textDark),
                    decoration: InputDecoration(
                      hintText:
                          'e.g. I prefer a black color T-shirt if possible.',
                      hintStyle: T.b2.copyWith(color: AppColors.textHint),
                      filled: true,
                      fillColor: AppColors.inputFill,
                      contentPadding: const EdgeInsets.all(14),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: AppColors.border),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              // Live Fee Calculation Card
              _Card(
                icon: Icons.receipt_long_rounded,
                title: 'Fee Summary',
                children: [
                  _FeeRow(
                    label: 'Alumnus Fee',
                    value: event.isPaid && event.alumniFee > 0
                        ? '${event.alumniFee.toStringAsFixed(0)} BDT'
                        : 'Free',
                  ),
                  if (event.allowGuests && _guests.isNotEmpty) ...[
                    if (_paidGuestCount > 0)
                      _FeeRow(
                        label:
                            'Paid Guests ($_paidGuestCount × ${event.guestFee.toStringAsFixed(0)} BDT)',
                        value:
                            '${(_paidGuestCount * event.guestFee).toStringAsFixed(0)} BDT',
                      ),
                    if (_freeGuestCount > 0)
                      _FeeRow(
                        label: event.freeGuestAgeLimit != null
                            ? 'Free Guests ($_freeGuestCount under age ${event.freeGuestAgeLimit})'
                            : 'Free Guests ($_freeGuestCount)',
                        value: '0 BDT',
                      ),
                  ],
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Divider(height: 1),
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('Total Payable', style: T.t1),
                      Text(
                        totalFee > 0
                            ? '${totalFee.toStringAsFixed(0)} BDT'
                            : 'Free (0 BDT)',
                        style: T.h2.copyWith(color: AppColors.primary),
                      ),
                    ],
                  ),
                ],
              ),

              // bKash Payment Section (required whenever totalPayable > 0)
              if (totalFee > 0) ...[
                const SizedBox(height: 14),
                _Card(
                  icon: Icons.account_balance_wallet_rounded,
                  title: 'bKash Payment Verification',
                  children: [
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFCE4EC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFF48FB1)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Send ${totalFee.toStringAsFixed(0)} BDT via bKash to:',
                            style: T.small.copyWith(
                              color: const Color(0xFF880E4F),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  event.bkashNumber ?? 'Not configured',
                                  style: T.h3.copyWith(
                                    color: const Color(0xFFC2185B),
                                    letterSpacing: 0.6,
                                  ),
                                ),
                              ),
                              if (event.bkashNumber != null &&
                                  event.bkashNumber!.isNotEmpty)
                                TextButton.icon(
                                  onPressed: () {
                                    Clipboard.setData(
                                      ClipboardData(text: event.bkashNumber!),
                                    );
                                    AppToast.info('bKash number copied');
                                  },
                                  icon: const Icon(
                                    Icons.copy_rounded,
                                    size: 16,
                                    color: Color(0xFFC2185B),
                                  ),
                                  label: Text(
                                    'Copy',
                                    style: T.caption.copyWith(
                                      color: const Color(0xFFC2185B),
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    AppTextField(
                      label: 'bKash Transaction ID (TrxID) *',
                      hint: 'e.g. 9G7H6J5K4L',
                      controller: _trxCtrl,
                    ),
                  ],
                ),
              ],
              const SizedBox(height: 22),

              AppButton(
                label: totalFee > 0
                    ? 'Submit Registration (${totalFee.toStringAsFixed(0)} BDT)'
                    : 'Confirm Registration',
                icon: Icons.check_circle_outline_rounded,
                onPressed: _submit,
                loading: _submitting,
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDynamicField(EventFormFieldDef f) {
    final labelText = f.required ? '${f.label} *' : f.label;
    switch (f.type) {
      case EventFieldType.text:
        return AppTextField(
          label: labelText,
          hint: 'Enter ${f.label.toLowerCase()}',
          controller: _textCtrls[f.id]!,
        );

      case EventFieldType.number:
        return AppTextField(
          label: labelText,
          hint: 'Enter number',
          controller: _textCtrls[f.id]!,
          keyboardType: TextInputType.number,
        );

      case EventFieldType.dropdown:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(labelText.toUpperCase(), style: T.label),
            const SizedBox(height: 6),
            DropdownButtonFormField<String>(
              value: _dropdownValues[f.id],
              hint: Text('Select ${f.label}', style: T.b2.copyWith(color: AppColors.textHint)),
              decoration: _dropDeco(),
              dropdownColor: AppColors.surface,
              items: f.options
                  .map((o) => DropdownMenuItem(value: o, child: Text(o, style: T.b2)))
                  .toList(),
              onChanged: (v) => setState(() => _dropdownValues[f.id] = v),
            ),
          ],
        );

      case EventFieldType.checkbox:
        if (f.options.isEmpty) {
          return Container(
            decoration: BoxDecoration(
              color: AppColors.inputFill,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.border),
            ),
            child: CheckboxListTile(
              value: _checkboxSingle[f.id] ?? false,
              activeColor: AppColors.primary,
              title: Text(labelText, style: T.b2),
              controlAffinity: ListTileControlAffinity.leading,
              onChanged: (v) =>
                  setState(() => _checkboxSingle[f.id] = v ?? false),
            ),
          );
        }
        final selected = _checkboxMulti[f.id]!;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(labelText.toUpperCase(), style: T.label),
            const SizedBox(height: 6),
            Container(
              decoration: BoxDecoration(
                color: AppColors.inputFill,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: f.options.map((opt) {
                  return CheckboxListTile(
                    value: selected.contains(opt),
                    activeColor: AppColors.primary,
                    dense: true,
                    title: Text(opt, style: T.b2),
                    controlAffinity: ListTileControlAffinity.leading,
                    onChanged: (checked) {
                      setState(() {
                        if (checked == true) {
                          selected.add(opt);
                        } else {
                          selected.remove(opt);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
            ),
          ],
        );
    }
  }
}

class _Card extends StatelessWidget {
  final IconData icon;
  final String title;
  final List<Widget> children;

  const _Card({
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

class _FeeRow extends StatelessWidget {
  final String label;
  final String value;

  const _FeeRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 3),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(child: Text(label, style: T.b2)),
        Text(value, style: T.t2),
      ],
    ),
  );
}
