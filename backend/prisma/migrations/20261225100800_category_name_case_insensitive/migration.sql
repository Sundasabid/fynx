-- A category name is unique per user and type, ignoring case.
--
-- Prisma's @@unique is case-sensitive, so on its own "Food" and "food" would
-- both be accepted and the app would show two categories that look identical.
-- Prisma cannot express a functional index, so the real constraint is
-- declared here. `CategoriesService` checks the same rule before writing, so
-- a clash comes back as a readable 409 rather than a constraint error.
CREATE UNIQUE INDEX "categories_user_id_type_lower_name_key"
  ON "categories" ("user_id", "type", lower("name"));
