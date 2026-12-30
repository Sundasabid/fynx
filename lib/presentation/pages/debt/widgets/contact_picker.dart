import 'package:flutter/material.dart';
import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../../../config/themes/app_colors.dart';
import '../../../../core/utils/contact_helper.dart';

/// How the address book read went.
enum ContactsStatus { loading, ready, refused }

/// The person this entry is with: search the address book, or show who was
/// picked.
class ContactPicker extends StatelessWidget {
  const ContactPicker({
    required this.status,
    required this.contacts,
    required this.selected,
    required this.isSearching,
    required this.searchController,
    required this.onSearch,
    required this.onSearchTapped,
    required this.onPicked,
    required this.onChangePerson,
    super.key,
  });

  final ContactsStatus status;
  final List<Contact> contacts;
  final Contact? selected;
  final bool isSearching;
  final TextEditingController searchController;
  final ValueChanged<String> onSearch;
  final VoidCallback onSearchTapped;
  final ValueChanged<Contact> onPicked;
  final VoidCallback onChangePerson;

  @override
  Widget build(BuildContext context) {
    final picked = selected;
    if (picked != null && !isSearching) {
      return _SelectedContact(contact: picked, onChange: onChangePerson);
    }

    return Column(
      children: [
        _SearchField(
          controller: searchController,
          onChanged: onSearch,
          onTap: onSearchTapped,
        ),
        if (isSearching)
          _ContactResults(
            status: status,
            contacts: contacts,
            onPicked: onPicked,
          ),
      ],
    );
  }
}

class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.controller,
    required this.onChanged,
    required this.onTap,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final faint = (isDark ? Colors.white : Colors.black).withValues(
      alpha: 0.05,
    );
    OutlineInputBorder border(Color color) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(20),
      borderSide: BorderSide(color: color),
    );

    return TextField(
      controller: controller,
      onChanged: onChanged,
      onTap: onTap,
      style: TextStyle(color: isDark ? Colors.white : Colors.black87),
      decoration: InputDecoration(
        labelText: 'Search phone contacts',
        prefixIcon: const Icon(Icons.search, color: AppColors.neon),
        filled: true,
        fillColor: faint,
        border: border(Colors.transparent),
        enabledBorder: border(faint),
        focusedBorder: border(AppColors.neon.withValues(alpha: 0.3)),
      ),
    );
  }
}

class _ContactResults extends StatelessWidget {
  const _ContactResults({
    required this.status,
    required this.contacts,
    required this.onPicked,
  });

  final ContactsStatus status;
  final List<Contact> contacts;
  final ValueChanged<Contact> onPicked;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;

    // A Material, not a coloured Container: a ListTile paints its ripple on
    // the nearest Material ancestor, so a background in between hides it —
    // and tapping a contact is the whole point of this list. Flutter says so
    // outright in debug ("ListTile background color or ink splashes may be
    // invisible"), which nothing was running to hear (audit H19).
    return Padding(
      padding: const EdgeInsets.only(top: 12),
      child: Material(
        color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.03),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        clipBehavior: Clip.antiAlias,
        child: SizedBox(
          height: 300,
          child: switch (status) {
            // The screen used to show an empty box while the address book was
            // still being read, which reads as "you have no contacts".
            ContactsStatus.loading => const Center(
              child: CircularProgressIndicator(color: AppColors.neon),
            ),
            ContactsStatus.refused => const SizedBox.shrink(),
            ContactsStatus.ready when contacts.isEmpty => const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'No contact matches that.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: Colors.grey,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
            ContactsStatus.ready => ListView.builder(
              itemCount: contacts.length,
              itemBuilder: (context, index) {
                final contact = contacts[index];
                return ListTile(
                  leading: CircleAvatar(
                    radius: 18,
                    backgroundColor: (isDark ? Colors.white : Colors.black)
                        .withValues(alpha: 0.05),
                    child: Text(
                      ContactHelper.initialOf(contact),
                      style: TextStyle(
                        color: isDark ? Colors.white70 : Colors.black54,
                        fontSize: 12,
                      ),
                    ),
                  ),
                  title: Text(
                    ContactHelper.nameOf(contact),
                    style: TextStyle(
                      color: isDark ? Colors.white : Colors.black87,
                      fontSize: 14,
                    ),
                  ),
                  subtitle: Text(
                    ContactHelper.phoneOf(contact) ?? 'No number',
                    style: TextStyle(
                      color: (isDark ? Colors.white : Colors.black).withValues(
                        alpha: 0.38,
                      ),
                      fontSize: 11,
                    ),
                  ),
                  onTap: () => onPicked(contact),
                );
              },
            ),
          },
        ),
      ),
    );
  }
}

class _SelectedContact extends StatelessWidget {
  const _SelectedContact({required this.contact, required this.onChange});

  final Contact contact;
  final VoidCallback onChange;

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final phone = ContactHelper.phoneOf(contact);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: AppColors.neon.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: AppColors.neon.withValues(alpha: 0.1),
            child: Text(
              ContactHelper.initialOf(contact),
              style: const TextStyle(color: AppColors.neon),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ContactHelper.nameOf(contact),
                  style: TextStyle(
                    color: isDark ? Colors.white : Colors.black87,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                if (phone != null)
                  Text(
                    phone,
                    style: TextStyle(
                      color: (isDark ? Colors.white : Colors.black).withValues(
                        alpha: 0.38,
                      ),
                      fontSize: 12,
                    ),
                  ),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Choose a different person',
            icon: const Icon(
              Icons.edit_rounded,
              color: AppColors.neon,
              size: 20,
            ),
            onPressed: onChange,
          ),
        ],
      ),
    );
  }
}

/// Shown when the person has not let the app read their contacts.
///
/// The screen used to leave a search box over an empty list, for ever, with
/// nothing said and nothing to do about it (audit H19). It sits above the
/// typed fields rather than inside the picker, because with no address book
/// the picker is not what the screen shows.
class ContactsRefusedNotice extends StatelessWidget {
  const ContactsRefusedNotice({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: (isDark ? Colors.white : Colors.black).withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Fynx cannot read your contacts.',
            style: theme.textTheme.bodyMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Type the name yourself, or allow contacts in Settings.',
            style: theme.textTheme.bodySmall?.copyWith(color: Colors.grey),
          ),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton(
              onPressed: openAppSettings,
              child: const Text('Open Settings'),
            ),
          ),
        ],
      ),
    );
  }
}
