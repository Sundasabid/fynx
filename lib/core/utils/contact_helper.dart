import 'package:flutter_contacts/flutter_contacts.dart';
import 'package:permission_handler/permission_handler.dart';

/// The address book, and whether the person let the app read it.
///
/// [ContactHelper.getContacts] used to answer a refusal with an empty list,
/// which a screen cannot tell from an empty address book: Add Debt showed a
/// search box over nothing, for ever, with no word about permission and no
/// way to grant it (audit H19).
typedef ContactBook = ({bool granted, List<Contact> contacts});

class ContactHelper {
  ContactHelper._();

  /// Asks for permission, then reads the contacts with their phone numbers.
  ///
  /// Photos are left out on purpose: the list draws initials, and a few
  /// thousand thumbnails is megabytes the screen has no use for
  /// (CLAUDE.md §1).
  static Future<ContactBook> getContacts() async {
    if (!await Permission.contacts.request().isGranted) {
      return (granted: false, contacts: const <Contact>[]);
    }
    final contacts = await FlutterContacts.getAll(
      properties: {ContactProperty.phone},
    );
    return (granted: true, contacts: contacts);
  }

  static List<Contact> filterContacts(List<Contact> contacts, String query) {
    final trimmed = query.trim().toLowerCase();
    if (trimmed.isEmpty) return contacts;
    return contacts
        .where(
          (contact) =>
              (contact.displayName ?? '').toLowerCase().contains(trimmed) ||
              contact.phones.any((phone) => phone.number.contains(trimmed)),
        )
        .toList();
  }

  /// The name to show for [contact], never blank.
  static String nameOf(Contact contact) {
    final name = (contact.displayName ?? '').trim();
    return name.isEmpty ? 'Unknown contact' : name;
  }

  /// Its first number, or null when it has none.
  static String? phoneOf(Contact contact) =>
      contact.phones.isEmpty ? null : contact.phones.first.number;

  /// The initial to put in the avatar.
  static String initialOf(Contact contact) {
    final name = nameOf(contact);
    return name == 'Unknown contact' ? '?' : name[0].toUpperCase();
  }
}
