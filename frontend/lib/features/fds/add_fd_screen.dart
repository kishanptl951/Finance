import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'fd_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/formatters.dart';
import '../../core/network/api_client.dart';

class AddFDScreen extends ConsumerStatefulWidget {
  final FixedDeposit? fd;

  const AddFDScreen({super.key, this.fd});

  @override
  ConsumerState<AddFDScreen> createState() => _AddFDScreenState();
}

class _AddFDScreenState extends ConsumerState<AddFDScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _nameController;
  late final TextEditingController _phoneController;
  late final TextEditingController _amountController;
  late final TextEditingController _rateController;
  late final TextEditingController _notesController;

  late DateTime _startDate;
  late DateTime _maturityDate;
  bool _isSaving = false;

  // Bank selection
  String? _selectedBank;
  List<String> _allBanks = [];
  bool _loadingBanks = true;

  // Live interest preview values
  double _monthlyInterest = 0;
  double _yearlyInterest = 0;
  double _totalInterest = 0;
  double _maturityAmount = 0;
  int _tenureMonths = 12;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.fd?.clientName ?? '');
    _phoneController = TextEditingController(text: widget.fd?.phone ?? '');
    _amountController = TextEditingController(text: widget.fd?.fdAmount.toString() ?? '');
    _rateController = TextEditingController(text: widget.fd?.interestRate.toString() ?? '');
    _notesController = TextEditingController(text: widget.fd?.notes ?? '');
    _startDate = widget.fd?.startDate ?? DateTime.now();
    _maturityDate = widget.fd?.maturityDate ?? DateTime.now().add(const Duration(days: 365));
    _selectedBank = widget.fd?.bankName;

    // Add listeners for live calculation
    _amountController.addListener(_recalculateInterest);
    _rateController.addListener(_recalculateInterest);

    // Fetch banks list
    _fetchBanks();

    // Initial calculation
    _recalculateInterest();
  }

  Future<void> _fetchBanks() async {
    try {
      final response = await ApiClient().dio.get('/fds/banks');
      final banks = List<String>.from(response.data);
      setState(() {
        _allBanks = banks;
        _loadingBanks = false;
      });
    } catch (e) {
      setState(() {
        _loadingBanks = false;
      });
    }
  }

  @override
  void dispose() {
    _amountController.removeListener(_recalculateInterest);
    _rateController.removeListener(_recalculateInterest);
    _nameController.dispose();
    _phoneController.dispose();
    _amountController.dispose();
    _rateController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  void _recalculateInterest() {
    final amount = double.tryParse(_amountController.text) ?? 0;
    final rate = double.tryParse(_rateController.text) ?? 0;

    // Calculate tenure in months from dates
    _tenureMonths = ((_maturityDate.year - _startDate.year) * 12 +
        (_maturityDate.month - _startDate.month));
    if (_tenureMonths <= 0) _tenureMonths = 12;

    setState(() {
      _monthlyInterest = amount * rate / 100 / 12;
      _yearlyInterest = amount * rate / 100;
      _totalInterest = _monthlyInterest * _tenureMonths;
      _maturityAmount = amount + _totalInterest;
    });
  }

  Future<void> _selectDate(BuildContext context, bool isStart) async {
    final initialDate = isStart ? _startDate : _maturityDate;

    // For maturity date, firstDate must be after start date
    final DateTime firstDate;
    if (isStart) {
      firstDate = DateTime(2000);
    } else {
      // Maturity date must be at least 1 day after start date
      firstDate = _startDate.add(const Duration(days: 1));
    }

    // Ensure initialDate is not before firstDate
    final DateTime safeInitialDate = initialDate.isBefore(firstDate) ? firstDate : initialDate;

    final picked = await showDatePicker(
      context: context,
      initialDate: safeInitialDate,
      firstDate: firstDate,
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() {
        if (isStart) {
          _startDate = picked;
          // If maturity date is now on or before start date, auto-adjust it
          if (_maturityDate.isBefore(_startDate) || _maturityDate.isAtSameMomentAs(_startDate)) {
            _maturityDate = _startDate.add(const Duration(days: 365));
          }
        } else {
          _maturityDate = picked;
        }
      });
      _recalculateInterest();
    }
  }

  void _save() async {
    if (_formKey.currentState!.validate()) {
      // Final validation: maturity date must be after start date
      if (_maturityDate.isBefore(_startDate) || _maturityDate.isAtSameMomentAs(_startDate)) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Maturity date must be after the start date.'),
            backgroundColor: AppColors.pending,
          ),
        );
        return;
      }

      if (_selectedBank == null || _selectedBank!.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please select a bank.'),
            backgroundColor: AppColors.pending,
          ),
        );
        return;
      }

      setState(() => _isSaving = true);

      final payload = {
        'client_name': _nameController.text.trim(),
        'phone': _phoneController.text.trim(),
        'bank_name': _selectedBank,
        'fd_amount': double.parse(_amountController.text),
        'interest_rate': double.parse(_rateController.text),
        'start_date': _startDate.toIso8601String().substring(0, 10),
        'maturity_date': _maturityDate.toIso8601String().substring(0, 10),
        'notes': _notesController.text.trim().isEmpty ? null : _notesController.text.trim(),
        'status': widget.fd?.status ?? 'Active'
      };

      try {
        if (widget.fd == null) {
          await ref.read(fdsProvider.notifier).addFD(payload);
        } else {
          await ref.read(fdsProvider.notifier).updateFD(widget.fd!.id, payload);
        }
        if (mounted) {
          Navigator.of(context).pop();
        }
      } catch (e) {
        setState(() => _isSaving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Failed to save Fixed Deposit.')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.fd != null;
    final hasValues = _monthlyInterest > 0;

    // Check if maturity date is invalid (for showing error indicator)
    final bool isDateInvalid = _maturityDate.isBefore(_startDate) || _maturityDate.isAtSameMomentAs(_startDate);

    return Scaffold(
      appBar: AppBar(
        title: Text(isEdit ? 'Edit Fixed Deposit' : 'Add Fixed Deposit'),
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
                  labelText: 'Client Name *',
                  helperText: 'Letters and spaces only',
                  prefixIcon: Icon(Icons.person),
                  border: OutlineInputBorder(),
                ),
                validator: (val) => val == null || val.isEmpty ? 'Enter client name' : null,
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
                validator: (val) => val == null || val.isEmpty ? 'Enter phone number' : null,
              ),
              const SizedBox(height: 16),

              // ── Bank Selection Dropdown ──
              _loadingBanks
                  ? const LinearProgressIndicator()
                  : Autocomplete<String>(
                      initialValue: TextEditingValue(text: _selectedBank ?? ''),
                      optionsBuilder: (TextEditingValue textEditingValue) {
                        if (textEditingValue.text.isEmpty) {
                          return _allBanks;
                        }
                        return _allBanks.where((bank) =>
                            bank.toLowerCase().contains(textEditingValue.text.toLowerCase()));
                      },
                      onSelected: (String selection) {
                        setState(() {
                          _selectedBank = selection;
                        });
                      },
                      fieldViewBuilder: (context, controller, focusNode, onEditingComplete) {
                        return TextFormField(
                          controller: controller,
                          focusNode: focusNode,
                          onEditingComplete: onEditingComplete,
                          decoration: const InputDecoration(
                            labelText: 'Bank Name *',
                            helperText: 'Select or type bank',
                            prefixIcon: Icon(Icons.account_balance),
                            border: OutlineInputBorder(),
                            hintText: 'Search or select a bank...',
                          ),
                          validator: (val) {
                            if (val == null || val.isEmpty) return 'Select a bank';
                            return null;
                          },
                          onChanged: (value) {
                            _selectedBank = value;
                          },
                        );
                      },
                      optionsViewBuilder: (context, onSelected, options) {
                        final isDark = Theme.of(context).brightness == Brightness.dark;
                        return Align(
                          alignment: Alignment.topLeft,
                          child: Material(
                            elevation: 6,
                            borderRadius: BorderRadius.circular(12),
                            child: Container(
                              constraints: BoxConstraints(
                                maxHeight: 250,
                                maxWidth: MediaQuery.of(context).size.width - 40,
                              ),
                              decoration: BoxDecoration(
                                color: isDark ? AppColors.cardDark : Colors.white,
                                borderRadius: BorderRadius.circular(12),
                                border: Border.all(color: isDark ? AppColors.borderDark : AppColors.borderLight),
                              ),
                              child: ListView.builder(
                                padding: EdgeInsets.zero,
                                shrinkWrap: true,
                                itemCount: options.length,
                                itemBuilder: (context, index) {
                                  final option = options.elementAt(index);
                                  return ListTile(
                                    dense: true,
                                    leading: const Icon(Icons.account_balance, size: 18, color: AppColors.primaryLight),
                                    title: Text(
                                      option,
                                      style: TextStyle(
                                        fontSize: 13,
                                        color: isDark ? AppColors.textPrimaryDark : AppColors.textPrimaryLight,
                                      ),
                                    ),
                                    onTap: () => onSelected(option),
                                  );
                                },
                              ),
                            ),
                          ),
                        );
                      },
                    ),

              const SizedBox(height: 16),
              Row(
                children: [
                  Expanded(
                    child: TextFormField(
                      controller: _amountController,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'FD Amount (₹) *',
                        helperText: 'Digits & decimal only',
                        prefixIcon: Icon(Icons.currency_rupee),
                        border: OutlineInputBorder(),
                      ),
                      validator: (val) {
                        if (val == null || val.isEmpty) return 'Enter FD amount';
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
                        AppColors.success.withOpacity(0.08),
                        AppColors.primary.withOpacity(0.06),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.success.withOpacity(0.25)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.auto_graph, size: 18, color: AppColors.success),
                          const SizedBox(width: 8),
                          const Text(
                            'Interest Preview',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              fontSize: 14,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '$_tenureMonths months',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: AppColors.primary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: _previewItem(
                              'Monthly',
                              Formatters.formatCurrency(_monthlyInterest),
                              AppColors.success,
                              Icons.calendar_month,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _previewItem(
                              'Yearly',
                              Formatters.formatCurrency(_yearlyInterest),
                              AppColors.warning,
                              Icons.date_range,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _previewItem(
                              'Total Interest',
                              Formatters.formatCurrency(_totalInterest),
                              Colors.deepOrange,
                              Icons.trending_up,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _previewItem(
                              'Maturity Amount',
                              Formatters.formatCurrency(_maturityAmount),
                              AppColors.primary,
                              Icons.account_balance_wallet,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 24),
              // Start Date selector
              ListTile(
                title: const Text('Start Date *'),
                subtitle: Text(Formatters.formatDate(_startDate)),
                trailing: const Icon(Icons.calendar_today),
                onTap: () => _selectDate(context, true),
                shape: RoundedRectangleBorder(
                  side: const BorderSide(color: AppColors.borderLight),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              const SizedBox(height: 12),
              // Maturity Date selector
              ListTile(
                title: const Text('Maturity Date *'),
                subtitle: Text(
                  Formatters.formatDate(_maturityDate),
                  style: TextStyle(
                    color: isDateInvalid ? AppColors.pending : null,
                    fontWeight: isDateInvalid ? FontWeight.bold : null,
                  ),
                ),
                trailing: Icon(
                  isDateInvalid ? Icons.error : Icons.calendar_today,
                  color: isDateInvalid ? AppColors.pending : null,
                ),
                onTap: () => _selectDate(context, false),
                shape: RoundedRectangleBorder(
                  side: BorderSide(
                    color: isDateInvalid ? AppColors.pending : AppColors.borderLight,
                    width: isDateInvalid ? 2 : 1,
                  ),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              if (isDateInvalid)
                Padding(
                  padding: const EdgeInsets.only(top: 6, left: 12),
                  child: Text(
                    '⚠ Maturity date must be after the start date',
                    style: TextStyle(
                      color: AppColors.pending,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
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
                        isEdit ? 'Save Changes' : 'Add Fixed Deposit',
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
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
      decoration: BoxDecoration(
        color: isDark ? AppColors.cardDark : Colors.white,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
        border: isDark ? Border.all(color: AppColors.borderDark) : null,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color.withOpacity(0.7)),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  fontSize: 11,
                  color: isDark ? AppColors.textSecondaryDark : AppColors.textSecondaryLight,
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
