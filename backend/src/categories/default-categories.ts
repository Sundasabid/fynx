import { CategoryType } from '@prisma/client';

/**
 * The categories a new user starts with.
 *
 * Copied field for field from `CategoryEntity.defaultCategories` in
 * `lib/domain/entities/category.dart`, so a fresh account looks exactly as it
 * does today. Seeded at sign-up and restored by `POST /categories/reset`.
 *
 * No ids here: each account gets its own UUIDs, and `isDefault` is what marks
 * a row as one of these. The app's local list uses stable `cat_*` ids, but
 * those are only its offline fallback — nothing else in the app refers to
 * them, and a text id in a uuid column would mean giving up the column type
 * that keeps every other id honest.
 */
export const DEFAULT_CATEGORIES: ReadonlyArray<{
  name: string;
  iconCodePoint: string;
  colorHex: string;
  type: CategoryType;
}> = [
  // Expenses
  {
    name: 'Groceries',
    iconCodePoint: '0xe586',
    colorHex: '0xFF4CAF50',
    type: CategoryType.expense,
  },
  {
    name: 'Dining',
    iconCodePoint: '0xe532',
    colorHex: '0xFFFF9800',
    type: CategoryType.expense,
  },
  {
    name: 'Transport',
    iconCodePoint: '0xe1d5',
    colorHex: '0xFF2196F3',
    type: CategoryType.expense,
  },
  {
    name: 'Shopping',
    iconCodePoint: '0xe59c',
    colorHex: '0xFF9C27B0',
    type: CategoryType.expense,
  },
  {
    name: 'Utilities',
    iconCodePoint: '0xe35d',
    colorHex: '0xFFFFC107',
    type: CategoryType.expense,
  },
  {
    name: 'Others',
    iconCodePoint: '0xe3c9',
    colorHex: '0xFF9E9E9E',
    type: CategoryType.expense,
  },

  // Income
  {
    name: 'Salary',
    iconCodePoint: '0xe227',
    colorHex: '0xFF4CAF50',
    type: CategoryType.income,
  },
  {
    name: 'Freelance',
    iconCodePoint: '0xf0155',
    colorHex: '0xFF009688',
    type: CategoryType.income,
  },
  {
    name: 'Investment',
    iconCodePoint: '0xe85d',
    colorHex: '0xFF2196F3',
    type: CategoryType.income,
  },
  {
    name: 'Gift',
    iconCodePoint: '0xe8f6',
    colorHex: '0xFFE91E63',
    type: CategoryType.income,
  },
  {
    name: 'Others (Income)',
    iconCodePoint: '0xe3c9',
    colorHex: '0xFF9E9E9E',
    type: CategoryType.income,
  },
];
