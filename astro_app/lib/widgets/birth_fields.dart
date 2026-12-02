import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme.dart';

/// Mutable holder for gender + birth date/time/place used by register & edit profile.
class BirthDetails {
  String? gender;
  DateTime? date;
  TimeOfDay? time;
  final TextEditingController place = TextEditingController();

  BirthDetails();

  factory BirthDetails.fromAccount(Map<String, dynamic> a) {
    final d = BirthDetails();
    d.gender = a['gender'];
    d.date = a['birth_date'] != null ? DateTime.tryParse(a['birth_date']) : null;
    final t = a['birth_time']?.toString();
    if (t != null && t.contains(':')) {
      final p = t.split(':');
      d.time = TimeOfDay(hour: int.tryParse(p[0]) ?? 0, minute: int.tryParse(p[1]) ?? 0);
    }
    d.place.text = a['birth_place'] ?? '';
    return d;
  }

  Map<String, dynamic> toJson() => {
        'gender': gender ?? '',
        'birth_date': date == null ? '' : DateFormat('yyyy-MM-dd').format(date!),
        'birth_time': time == null
            ? ''
            : '${time!.hour.toString().padLeft(2, '0')}:${time!.minute.toString().padLeft(2, '0')}',
        'birth_place': place.text.trim(),
      };
}

class BirthFields extends StatefulWidget {
  final BirthDetails details;

  const BirthFields({super.key, required this.details});

  @override
  State<BirthFields> createState() => _BirthFieldsState();
}

class _BirthFieldsState extends State<BirthFields> {
  BirthDetails get d => widget.details;

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: d.date ?? DateTime(now.year - 25),
      firstDate: DateTime(1920),
      lastDate: now,
      helpText: 'Date of birth',
    );
    if (picked != null) setState(() => d.date = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: d.time ?? const TimeOfDay(hour: 6, minute: 0),
      helpText: 'Time of birth',
    );
    if (picked != null) setState(() => d.time = picked);
  }

  Widget _pickerTile(IconData icon, String label, String? value, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: InputDecorator(
        decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
        child: Text(value ?? 'Select', style: TextStyle(color: value == null ? AppColors.muted : AppColors.ink)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 8,
          children: ['Male', 'Female', 'Other'].map((g) {
            return ChoiceChip(
              label: Text(g),
              selected: d.gender == g,
              onSelected: (_) => setState(() => d.gender = g),
              selectedColor: AppColors.soft,
            );
          }).toList(),
        ),
        const SizedBox(height: 12),
        Row(children: [
          Expanded(
            child: _pickerTile(Icons.cake_outlined, 'Date of birth',
                d.date == null ? null : DateFormat('d MMM yyyy').format(d.date!), _pickDate),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _pickerTile(Icons.schedule, 'Time of birth', d.time?.format(context), _pickTime),
          ),
        ]),
        const SizedBox(height: 12),
        TextFormField(
          controller: d.place,
          textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Place of birth', prefixIcon: Icon(Icons.place_outlined)),
        ),
      ],
    );
  }
}
