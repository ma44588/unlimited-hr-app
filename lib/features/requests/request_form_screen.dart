import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../app/theme.dart';
import '../../core/api_client.dart';
import '../../core/data.dart';
import '../../core/format.dart';
import '../../core/session.dart';
import '../../widgets/ui.dart';

/// One screen for every request type: advance, leave, perm, fix, expense, letter.
class RequestFormScreen extends ConsumerStatefulWidget {
  const RequestFormScreen({super.key, required this.type, this.date});
  final String type;
  final DateTime? date;
  @override
  ConsumerState<RequestFormScreen> createState() => _RequestFormScreenState();
}

class _RequestFormScreenState extends ConsumerState<RequestFormScreen> {
  final _amount = TextEditingController();
  final _reason = TextEditingController();
  final _to = TextEditingController();
  int _installments = 4;
  int? _typeId;
  DateTimeRange? _range;
  late DateTime _date = widget.date ?? DateTime.now();
  TimeOfDay? _from, _until;
  String _category = 'transport';
  String _letter = 'salary';
  String _lang = 'ar';
  XFile? _receipt;
  bool _busy = false;
  String? _err;

  static const _titles = {
    'advance': ('طلب سلفة', 'تُخصم على أقساط من راتبك'),
    'leave': ('طلب إجازة', 'يوصل لمديرك المباشر للاعتماد'),
    'perm': ('طلب استئذان', 'خروج لساعات خلال الدوام'),
    'fix': ('تصحيح بصمة', 'لو نسيت تسجّل حضور أو انصراف'),
    'expense': ('مطالبة مصروفات', 'استرداد مبلغ صرفته للشغل'),
    'letter': ('خطاب تعريف', 'خطاب رسمي من الموارد البشرية'),
  };

  @override
  void initState() {
    super.initState();
    _amount.text = widget.type == 'advance' ? '2000' : '';
  }

  String _d(DateTime x) => '${x.year}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')}';
  String _t(TimeOfDay t) => '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';
  String _show(TimeOfDay t) => time12(DateTime(2000, 1, 1, t.hour, t.minute));

  Future<void> _submit() async {
    final api = ref.read(apiProvider);
    final reason = _reason.text.trim();
    String? err;
    String path = '/requests';
    Map<String, dynamic>? body;
    final amount = double.tryParse(_amount.text.replaceAll(',', '')) ?? 0;
    switch (widget.type) {
      case 'advance':
        if (amount <= 0) err = 'اكتب المبلغ';
        path = '/advances';
        body = {'amount': amount, 'installments': _installments, 'reason': reason};
      case 'leave':
        if (_typeId == null) {
          err = 'اختار نوع الإجازة';
        } else if (_range == null) {
          err = 'اختار التواريخ';
        }
        path = '/leaves';
        if (err == null) body = {'type_id': _typeId, 'date_from': _d(_range!.start), 'date_to': _d(_range!.end), 'note': reason};
      case 'perm':
        if (_from == null || _until == null) {
          err = 'اختار وقت الخروج والرجوع';
        } else if (_until!.hour * 60 + _until!.minute <= _from!.hour * 60 + _from!.minute) {
          err = 'وقت الرجوع لازم يكون بعد وقت الخروج';
        } else if (reason.isEmpty) {
          err = 'اكتب سبب الاستئذان';
        }
        body = {'kind': 'permission', 'date': _d(_date), 'hour_from': _from == null ? null : _t(_from!), 'hour_to': _until == null ? null : _t(_until!), 'reason': reason};
      case 'fix':
        if (_from == null && _until == null) {
          err = 'اكتب وقت الحضور أو الانصراف الصحيح';
        } else if (reason.isEmpty) {
          err = 'اكتب سبب التصحيح';
        }
        body = {'kind': 'attendance_fix', 'date': _d(_date), 'check_in': _from == null ? null : _t(_from!), 'check_out': _until == null ? null : _t(_until!), 'reason': reason};
      case 'expense':
        if (amount <= 0) {
          err = 'اكتب المبلغ';
        } else if (reason.isEmpty) {
          err = 'اكتب وصف المصروف';
        }
        String? receipt;
        if (_receipt != null) receipt = base64Encode(await _receipt!.readAsBytes());
        body = {'kind': 'expense', 'date': _d(_date), 'amount': amount, 'category': _category, 'description': reason, 'receipt': receipt};
      case 'letter':
        if (_to.text.trim().isEmpty) err = 'اكتب الجهة الموجّه لها الخطاب';
        body = {'kind': 'letter', 'letter_type': _letter, 'addressed_to': _to.text.trim(), 'language': _lang, 'reason': reason};
    }
    if (err != null) return setState(() => _err = err);
    setState(() {
      _busy = true;
      _err = null;
    });
    try {
      await api.post(path, body!);
      refreshAll(ref);
      ref.invalidate(leaveTypesProvider);
      if (!mounted) return;
      toast(context, 'تم إرسال ${_titles[widget.type]!.$1.replaceFirst('طلب ', '')} للاعتماد');
      Navigator.of(context).pop();
    } on ApiException catch (e) {
      setState(() {
        _busy = false;
        _err = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final (title, sub) = _titles[widget.type] ?? ('طلب', '');
    final fields = switch (widget.type) {
      'advance' => _advance(),
      'leave' => _leave(),
      'perm' => _perm(),
      'fix' => _fix(),
      'expense' => _expense(),
      'letter' => _letterForm(),
      _ => <Widget>[],
    };
    final reasonLabel = switch (widget.type) {
      'advance' => 'السبب',
      'expense' => 'وصف المصروف',
      'perm' || 'fix' => 'السبب',
      _ => 'ملاحظة (اختياري)',
    };
    return AuraPage(
      back: true,
      title: title,
      subtitle: sub,
      children: [
        ...fields,
        AppField(label: reasonLabel, controller: _reason, maxLines: 3),
        if (_err != null)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: Brand.noBg, borderRadius: BorderRadius.circular(14)),
            child: Text(_err!, style: const TextStyle(color: Brand.no, fontWeight: FontWeight.w600)),
          ),
        GradButton(label: 'إرسال الطلب', icon: Icons.send_rounded, busy: _busy, onPressed: _submit),
      ],
    );
  }

  // ---------------------------------------------------------------- pickers
  Widget _pickRow(IconData icon, String label, String value, VoidCallback onTap, {Widget? trailing}) => AppCard(
        onTap: onTap,
        child: Row(children: [
          IconTile(icon: icon),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
              Muted(value),
            ]),
          ),
          trailing ?? const Icon(Icons.chevron_left_rounded, color: Color(0xFFA49CB0)),
        ]),
      );

  Widget _datePick({int back = 60, int ahead = 60}) => _pickRow(Icons.calendar_today_rounded, 'اليوم', fullDate(_date), () async {
        final now = DateTime.now();
        final d = await showDatePicker(
          context: context,
          initialDate: _date,
          firstDate: now.subtract(Duration(days: back)),
          lastDate: now.add(Duration(days: ahead)),
        );
        if (d != null) setState(() => _date = d);
      });

  Widget _timePair(String a, String b) => AppCard(
        padding: const EdgeInsets.all(8),
        child: Row(children: [
          Expanded(child: _timeCell(a, _from, (t) => _from = t)),
          Container(width: 1, height: 44, color: Brand.line),
          Expanded(child: _timeCell(b, _until, (t) => _until = t)),
        ]),
      );

  Widget _timeCell(String label, TimeOfDay? value, void Function(TimeOfDay) set) => InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () async {
          final t = await showTimePicker(context: context, initialTime: value ?? const TimeOfDay(hour: 9, minute: 0));
          if (t != null) setState(() => set(t));
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(children: [
            Muted(label),
            Num(value == null ? '--:--' : _show(value), size: 20, color: value == null ? Brand.muted : Brand.deep),
          ]),
        ),
      );

  Widget _chips(List<(String, String)> opts, String value, void Function(String) set) => Wrap(spacing: 6, runSpacing: 6, children: [
        for (final (k, l) in opts)
          ChoiceChip(
            label: Text(l),
            selected: value == k,
            onSelected: (_) => setState(() => set(k)),
            selectedColor: Brand.deep,
            backgroundColor: Colors.white,
            labelStyle: TextStyle(color: value == k ? Colors.white : Brand.ink, fontWeight: FontWeight.w600),
            showCheckmark: false,
          ),
      ]);

  Widget _amountCard({String label = 'المبلغ المطلوب', Widget? below}) {
    return AppCard(
      padding: const EdgeInsets.all(20),
      child: Column(children: [
        Muted(label),
        const SizedBox(height: 8),
        Container(
          decoration: BoxDecoration(color: const Color(0xFFF8F5FB), borderRadius: BorderRadius.circular(15)),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            SizedBox(
              width: 170,
              child: TextField(
                controller: _amount,
                textAlign: TextAlign.center,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp(r'[0-9.]'))],
                onChanged: (_) => setState(() {}),
                decoration: const InputDecoration(border: InputBorder.none, hintText: '0'),
                style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w700, color: Brand.deep),
              ),
            ),
            Text(ref.watch(currencyProvider), style: const TextStyle(color: Brand.muted, fontWeight: FontWeight.w700)),
          ]),
        ),
        if (below != null) ...[const SizedBox(height: 12), below],
      ]),
    );
  }

  // ---------------------------------------------------------------- forms
  List<Widget> _advance() {
    final a = double.tryParse(_amount.text.replaceAll(',', '')) ?? 0;
    final per = _installments == 0 ? 0 : a / _installments;
    return [
      _amountCard(
        below: Wrap(spacing: 6, alignment: WrapAlignment.center, children: [
          for (final v in [1000, 2000, 3000, 4000])
            ChoiceChip(
              label: Text(money(v)),
              selected: a == v,
              onSelected: (_) => setState(() => _amount.text = '$v'),
              selectedColor: Brand.deep,
              backgroundColor: Colors.white,
              labelStyle: TextStyle(color: a == v ? Colors.white : Brand.ink, fontWeight: FontWeight.w600),
              showCheckmark: false,
            ),
        ]),
      ),
      AppCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const Text('عدد الأقساط', style: TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 10),
          Segmented<int>(
            options: const [(1, 'شهر'), (2, '2'), (3, '3'), (4, '4'), (6, '6')],
            value: _installments,
            onChanged: (v) => setState(() => _installments = v),
          ),
          const SizedBox(height: 12),
          Row(children: [const Muted('القسط الشهري'), const Spacer(), Num('${money(per)} ${ref.watch(currencyProvider)}', color: Brand.deep)]),
          const SizedBox(height: 4),
          const Muted('الحد الأقصى بيتحدد حسب راتبك الأساسي وسياسة الشركة', size: 11.5),
        ]),
      ),
    ];
  }

  List<Widget> _leave() {
    final types = ref.watch(leaveTypesProvider);
    final days = _range == null ? 0 : _range!.end.difference(_range!.start).inDays + 1;
    return [
      types.when(
        loading: () => const LoadingCard(),
        error: (e, _) => ErrorCard(e, onRetry: () => ref.invalidate(leaveTypesProvider)),
        data: (list) => AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Column(children: [
            for (final t in list)
              ListTile(
                onTap: () => setState(() => _typeId = (t['id'] as num).toInt()),
                leading: Icon(
                  _typeId == (t['id'] as num).toInt() ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                  color: _typeId == (t['id'] as num).toInt() ? Brand.deep : Brand.muted,
                ),
                title: Text('${t['name']}', style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                subtitle: t['requires_allocation'] != true || t['remaining_days'] == null
                    ? null
                    : Muted('الرصيد المتاح ${(t['remaining_days'] as num).toStringAsFixed(0)} يوم'),
              ),
          ]),
        ),
      ),
      _pickRow(
        Icons.date_range_rounded,
        'التاريخ',
        _range == null ? 'اضغط لاختيار من – إلى' : '${shortDate(_range!.start)} ← ${shortDate(_range!.end)}',
        () async {
          final now = DateTime.now();
          final r = await showDateRangePicker(
            context: context,
            firstDate: now.subtract(const Duration(days: 30)),
            lastDate: now.add(const Duration(days: 365)),
            initialDateRange: _range,
          );
          if (r != null) setState(() => _range = r);
        },
        trailing: days > 0 ? Tag('$days يوم') : null,
      ),
    ];
  }

  List<Widget> _perm() {
    final mins = (_from == null || _until == null) ? 0 : (_until!.hour * 60 + _until!.minute) - (_from!.hour * 60 + _from!.minute);
    return [
      _datePick(back: 7),
      _timePair('وقت الخروج', 'وقت الرجوع'),
      if (mins > 0) Center(child: Tag('المدة ${hm(Duration(minutes: mins))} ساعة')),
    ];
  }

  List<Widget> _fix() => [
        _datePick(back: 30, ahead: 0),
        _timePair('الحضور الصحيح', 'الانصراف الصحيح'),
        const Muted('اكتب الوقت اللي محتاج يتصحّح بس، وسيب التاني فاضي', size: 12, align: TextAlign.center),
      ];

  List<Widget> _expense() => [
        _amountCard(label: 'المبلغ'),
        _datePick(back: 90, ahead: 0),
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('النوع', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            _chips(const [('transport', 'مواصلات'), ('meals', 'وجبات'), ('purchase', 'مشتريات'), ('travel', 'سفر'), ('other', 'أخرى')], _category,
                (v) => _category = v),
          ]),
        ),
        _pickRow(
          Icons.receipt_long_outlined,
          'صورة الفاتورة',
          _receipt == null ? 'اختياري · صوّر الفاتورة أو اختارها من الصور' : 'تم إرفاق ${_receipt!.name}',
          () async {
            final source = await showModalBottomSheet<ImageSource>(
              context: context,
              builder: (c) => SafeArea(
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  ListTile(leading: const Icon(Icons.photo_camera_outlined), title: const Text('تصوير'), onTap: () => Navigator.pop(c, ImageSource.camera)),
                  ListTile(leading: const Icon(Icons.photo_library_outlined), title: const Text('من الصور'), onTap: () => Navigator.pop(c, ImageSource.gallery)),
                ]),
              ),
            );
            if (source == null) return;
            try {
              final f = await ImagePicker().pickImage(source: source, maxWidth: 1600, imageQuality: 70);
              if (f != null) setState(() => _receipt = f);
            } catch (_) {
              if (mounted) toast(context, 'مش قادر أفتح الكاميرا أو الصور', error: true);
            }
          },
          trailing: _receipt == null ? null : const Icon(Icons.check_circle_rounded, color: Brand.ok),
        ),
      ];

  List<Widget> _letterForm() => [
        AppCard(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('نوع الخطاب', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            _chips(const [('salary', 'تعريف بالراتب'), ('no_salary', 'تعريف بدون راتب'), ('experience', 'شهادة خبرة')], _letter, (v) => _letter = v),
            const SizedBox(height: 14),
            const Text('اللغة', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 10),
            Segmented<String>(options: const [('ar', 'عربي'), ('en', 'English')], value: _lang, onChanged: (v) => setState(() => _lang = v)),
          ]),
        ),
        AppField(label: 'موجّه إلى', controller: _to, icon: Icons.account_balance_outlined, hint: 'مثال: البنك الأهلي / السفارة / إلى من يهمه الأمر'),
      ];
}
