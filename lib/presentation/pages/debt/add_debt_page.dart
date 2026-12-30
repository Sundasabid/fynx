import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:uuid/uuid.dart';

import '../../../core/money/money.dart';
import '../../../core/utils/app_logger.dart';
import '../../../core/utils/contact_helper.dart';
import '../../../core/utils/debouncer.dart';
import '../../../core/widgets/feedback/app_toast.dart';
import '../../../domain/entities/debt.dart';
import '../../bloc/debt/debt_bloc.dart';
import '../../bloc/debt/debt_event.dart';
import '../../bloc/debt/debt_state.dart';
import 'widgets/contact_picker.dart';
import 'widgets/debt_form_parts.dart';
import 'widgets/debt_type_selector.dart';

/// Records money lent or borrowed.
///
/// What it used to do with a form it would not accept was nothing at all:
/// `_submit` returned on a blank amount, on an unreadable one, on a blank
/// name and on no contact chosen, each without a word, so SAVE ENTRY did
/// nothing and said nothing. An amount of "abc" was not refused either — it
/// fell through `Money.tryParse(...) ?? 0` and **saved a debt of zero**. A
/// failed save was never shown, and two taps made two entries (audit H19,
/// CLAUDE.md §9).
class AddDebtPage extends StatefulWidget {
  const AddDebtPage({super.key, this.readContacts = ContactHelper.getContacts});

  /// How the address book is read.
  ///
  /// Injected so a test can stand the screen up without the contacts plugin
  /// and a real permission prompt (CLAUDE.md §2: never reach for a
  /// dependency from inside a widget).
  final Future<ContactBook> Function() readContacts;

  @override
  State<AddDebtPage> createState() => _AddDebtPageState();
}

class _AddDebtPageState extends State<AddDebtPage> {
  final _formKey = GlobalKey<FormState>();
  final _amountController = TextEditingController();
  final _searchController = TextEditingController();
  final _manualNameController = TextEditingController();
  final _manualPhoneController = TextEditingController();
  final _searchDebounce = Debouncer();

  DebtType _selectedType = DebtType.lended;
  Contact? _selectedContact;
  List<Contact> _allContacts = const [];
  List<Contact> _filteredContacts = const [];
  ContactsStatus _contactsStatus = ContactsStatus.loading;
  bool _isSearching = false;
  bool _isManualMode = false;
  bool _saving = false;

  /// Set when the form was submitted with nobody chosen. A contact is not a
  /// [FormField], so it needs saying somewhere.
  String? _personError;

  @override
  void initState() {
    super.initState();
    _loadContacts();
  }

  Future<void> _loadContacts() async {
    ContactBook book;
    try {
      book = await widget.readContacts();
    } catch (error) {
      // A platform that cannot answer at all is, to the person, the same as
      // a refusal: the address book is unavailable and the name has to be
      // typed. Logged rather than swallowed (CLAUDE.md never-ignore 11).
      AppLogger.error('debts', 'the address book could not be read', error);
      book = (granted: false, contacts: const <Contact>[]);
    }
    // The read is asynchronous and the person can leave while it runs.
    if (!mounted) return;
    setState(() {
      _allContacts = book.contacts;
      _filteredContacts = book.contacts;
      _contactsStatus = book.granted
          ? ContactsStatus.ready
          : ContactsStatus.refused;
      // Nothing to search, so the form opens on the manual fields rather
      // than on a box that cannot help.
      if (!book.granted) _isManualMode = true;
    });
  }

  /// A phone's address book can hold thousands of entries, so the filter
  /// waits for a pause in typing rather than running on every keystroke
  /// (audit H7).
  void _onSearch(String query) => _searchDebounce.run(() {
    if (!mounted) return;
    setState(() {
      _filteredContacts = ContactHelper.filterContacts(_allContacts, query);
    });
  });

  @override
  void dispose() {
    // None of these were disposed before (audit M2).
    _searchDebounce.dispose();
    _amountController.dispose();
    _searchController.dispose();
    _manualNameController.dispose();
    _manualPhoneController.dispose();
    super.dispose();
  }

  /// Who the entry is with, or null when the form does not say yet.
  ({String name, String? phone})? _person() {
    if (_isManualMode) {
      final name = _manualNameController.text.trim();
      if (name.isEmpty) return null;
      final phone = _manualPhoneController.text.trim();
      return (name: name, phone: phone.isEmpty ? null : phone);
    }
    final contact = _selectedContact;
    if (contact == null) return null;
    return (
      name: ContactHelper.nameOf(contact),
      phone: ContactHelper.phoneOf(contact),
    );
  }

  void _submit() {
    // The save is in flight; a second tap would add the entry twice, with a
    // second UUID, so the server could not tell them apart (CLAUDE.md §9).
    if (_saving) return;

    final person = _person();
    final formOk = _formKey.currentState?.validate() ?? false;
    setState(() {
      _personError = person == null
          ? (_isManualMode ? 'A name is required.' : 'Choose who this is with.')
          : null;
    });
    if (!formOk || person == null) return;

    // Already refused by Validators.amount; read through the same parse so
    // nothing can slip in as a zero.
    final amountMinor = Money.tryParse(_amountController.text);
    if (amountMinor == null || amountMinor <= 0) return;

    setState(() => _saving = true);
    context.read<DebtBloc>().add(
      AddDebtRequested(
        DebtEntity(
          id: const Uuid().v4(),
          personName: person.name,
          phoneNumber: person.phone,
          amountMinor: amountMinor,
          dateTime: DateTime.now(),
          type: _selectedType,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return BlocListener<DebtBloc, DebtState>(
      listenWhen: (previous, current) =>
          previous.addSuccess != current.addSuccess ||
          previous.failure != current.failure,
      listener: (context, state) {
        if (state.addSuccess) {
          Navigator.pop(context);
          return;
        }
        final message = state.errorMessage;
        if (message != null) {
          // A failed save used to leave the person on the form with no word
          // at all, and the button still looking ready (audit H2).
          setState(() => _saving = false);
          AppToast.error(context, message);
        }
      },
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        appBar: AppBar(
          backgroundColor: theme.scaffoldBackgroundColor,
          elevation: 0,
          centerTitle: true,
          title: Text(
            'NEW ENTRY',
            style: TextStyle(
              letterSpacing: 2,
              fontWeight: FontWeight.w900,
              fontSize: 14,
              color: isDark ? Colors.white : Colors.black87,
            ),
          ),
          leading: IconButton(
            tooltip: 'Close without saving',
            icon: Icon(
              Icons.close,
              color: isDark ? Colors.white70 : Colors.black54,
            ),
            onPressed: () => Navigator.pop(context),
          ),
        ),
        body: SafeArea(
          child: Form(
            key: _formKey,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DebtAmountField(controller: _amountController),
                  const SizedBox(height: 40),
                  DebtTypeSelector(
                    selected: _selectedType,
                    onChanged: (type) => setState(() => _selectedType = type),
                  ),
                  const SizedBox(height: 32),
                  DebtWhoHeader(
                    isManualMode: _isManualMode,
                    canChooseContact: _contactsStatus != ContactsStatus.refused,
                    onToggle: () => setState(() {
                      _isManualMode = !_isManualMode;
                      _isSearching = false;
                      _personError = null;
                    }),
                  ),
                  const SizedBox(height: 12),
                  if (_contactsStatus == ContactsStatus.refused) ...[
                    const ContactsRefusedNotice(),
                    const SizedBox(height: 12),
                  ],
                  if (_isManualMode)
                    DebtManualFields(
                      nameController: _manualNameController,
                      phoneController: _manualPhoneController,
                      onNameChanged: (_) {
                        if (_personError != null) {
                          setState(() => _personError = null);
                        }
                      },
                    )
                  else
                    ContactPicker(
                      status: _contactsStatus,
                      contacts: _filteredContacts,
                      selected: _selectedContact,
                      isSearching: _isSearching,
                      searchController: _searchController,
                      onSearch: _onSearch,
                      onSearchTapped: () => setState(() => _isSearching = true),
                      onPicked: (contact) => setState(() {
                        _selectedContact = contact;
                        _isSearching = false;
                        _personError = null;
                        _searchController.clear();
                        _filteredContacts = _allContacts;
                      }),
                      onChangePerson: () => setState(() => _isSearching = true),
                    ),
                  if (_personError != null)
                    DebtPersonError(message: _personError!),
                  const SizedBox(height: 60),
                  DebtSaveButton(saving: _saving, onPressed: _submit),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
