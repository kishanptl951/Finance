import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'borrower_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';

class AddBorrowerScreen extends ConsumerStatefulWidget {
  final Borrower? borrower; // If not null, we are editing

  const AddBorrowerScreen({super.key, this.borrower});

  @override
  ConsumerState<AddBorrowerScreen> createState() => _AddBorrowerScreenState();
}

class _AddBorrowerScreenState extends ConsumerState<AddBorrowerScreen> {
  final _formKey = GlobalKey<FormState>();
  
  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _addressController;
  late final TextEditingController _loanController;
  late final TextEditingController _rateController;
  late final TextEditingController _notesController;

  late DateTime _startDate;

  bool _isSaving = false;

  // Live interest preview values
  double _monthlyInterest = 0;


  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.borrower?.name ?? '');
    _phoneController = TextEditingController(text: widget.borrower?.phone ?? '');
    _addressController = TextEditingController(text: widget.borrower?.address ?? '');
    _loanController = TextEditingController(text: widget.borrower?.loanAmount.toString() ?? '');
    _rateController = TextEditingController(text: widget.borrower?.interestRate.toString() ?? '');
    _startDate = widget.borrower?.startDate ?? DateTime.now();
    _notesController = TextEditingController(text: widget.borrower?.notes ?? '');

    // Add listeners for live calculation
    _loanController.addListener(_recalculateInterest);
    _rateController.addListener(_recalculateInterest);

    // Initial calculation
    _recalculateInterest();
  }

  @override
  void dispose() {
    _loanController.removeListener(_recalculateInterest);
    _rateController.removeListener(_recalculateInterest);
    _nameController.dispose();
    _phoneController.dispose();
    _addressController.dispose();
    _loanController.dispose();
    _rateController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _recalculateInterest() {
    final amount = double.tryParse(_loanController.text) ?? 0;
    final rate = double.tryParse(_rateController.text) ?? 0;

    setState(() {
      _monthlyInterest = amount * rate / 100;

    });
  }

  void _save() async {
    if (_formKey.currentState!.validate()) {
      setState(() => _isSaving = true);
      
      final payload = {
        'name': _nameController.text.trim(),
        'phone': _phoneController.text.trim(),
        'address': _addressController.text.trim().isEmpty ? null : _addressController.text.trim(),
        'loan_amount': double.parse(_loanController.text),
        'interest_rate': double.parse(_rateController.text),
        'start_date': _startDate.toIso8601String().substring(0, 10),
        'notes': _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
      };

      try {
        if (widget.borrower == null) {
          await ref.read(borrowersProvider.notifier).addBorrower(payload);
        } else {
          await ref.read(borrowersProvider.notifier).updateBorrower(widget.borrower!.id, payload);
        }
        if (mounted) {
          Navigator.of(context).pop();
        }
      } catch (e) {
        setState(() => _isSaving = false);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Failed to save borrower. Please try again.')),
          );
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.borrower != null;
    final hasValues = _monthlyInterest > 0;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEdit ? 'Edit Borrower' : 'Add Borrower'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              TextFormField(
                controller: _nameController,
                decoration: const InputDecoration(
                  labelText: 'Full Name *',
                  helperText: 'Letters and spaces only',
                  prefixIcon: Icon(Icons.person),
                  border: OutlineInputBorder(),
                ),
                validator: (val) => val == null || val.isEmpty ? 'Please enter borrower name' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: const InputDecoration(
                  labelText: 'Phone Number *',
                  helperText: 'Digits only (0-9)',
                  prefixIcon: Icon(Icons.phone),
                  border: OutlineInputBorder(),
                ),
                validator: (val) => val == null || val.isEmpty ? 'Please enter phone number' : null,
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _addressController,
                decoration: const InputDecoration(
                  labelText: 'Address',
                  helperText: 'Optional',
                  prefixIcon: Icon(Icons.location_on),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _loanController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Loan Amount (₹) *',
                        helperText: 'Digits & decimal only',
                        prefixIcon: Icon(Icons.currency_rupee),
                        border: OutlineInputBorder(),
                      ),
                      validator: (val) {
                        if (val == null || val.isEmpty) return 'Enter loan amount';
                        if (double.tryParse(val) == null) return 'Invalid amount';
                        return null;
                      },
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _rateController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Interest Rate (%) *',
                        helperText: 'Digits & decimal only',
                        prefixIcon: Icon(Icons.percent),
                        border: OutlineInputBorder(),
                      ),
                      validator: (val) {
                        if (val == null || val.isEmpty) return 'Enter interest rate';
                        if (double.tryParse(val) == null) return 'Invalid rate';
                        return null;
                      },
                    ),
                  ),
                ],
              ),

              // ── Live Interest Preview Card ──
              if (hasValues) ...[
                const SizedBox(height: 20),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  curve: Curves.easeInOut,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        AppColors.primary.withValues(alpha: 0.08),
                        AppColors.success.withValues(alpha: 0.06),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.primary.withValues(alpha: 0.2)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.calculate, size: 18, color: AppColors.primary),
                          const SizedBox(width: 8),
                          const Text(
                            'Collection Preview',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: _previewItem(
                              'Monthly Collection',
                              Formatters.formatCurrency(_monthlyInterest),
                              AppColors.success,
                              Icons.calendar_month,
                            ),
                          ),

                        ],
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 16),
              InkWell(
                onTap: () async {
                  final date = await showDatePicker(
                    context: context,
                    initialDate: _startDate,
                    firstDate: DateTime(2000),
                    lastDate: DateTime(2100),
                  );
                  if (date != null) {
                    setState(() => _startDate = date);
                  }
                },
                child: InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Start Date (Loan Date) *',
                    prefixIcon: Icon(Icons.calendar_month),
                    border: OutlineInputBorder(),
                  ),
                  child: Text(
                    Formatters.formatDate(_startDate),
                    style: const TextStyle(fontSize: 16),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _notesController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Notes (optional)',
                  prefixIcon: Icon(Icons.notes),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 32),
              ElevatedButton(
                onPressed: _isSaving ? null : _save,
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: _isSaving
                    ? const CircularProgressIndicator(color: Colors.white)
                    : Text(
                        isEdit ? 'Save Changes' : 'Add Borrower',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _previewItem(String label, String value, Color color, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color.withValues(alpha: 0.7)),
              const SizedBox(width: 4),
              Text(
                label,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textSecondaryLight,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 14,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
