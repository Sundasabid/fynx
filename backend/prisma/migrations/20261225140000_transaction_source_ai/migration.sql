-- A transaction the chat assistant proposed and the user approved.
--
-- Added rather than folded into 'manual' so the row stays identifiable after
-- the fact: it went through the same validation and the same confirmation as
-- anything typed by hand, but where it came from is worth keeping.
--
-- ALTER TYPE ... ADD VALUE cannot run inside a transaction block in older
-- PostgreSQL, and Prisma wraps a migration in one, so IF NOT EXISTS keeps
-- this re-runnable rather than needing the wrapper disabled.
ALTER TYPE "TransactionSource" ADD VALUE IF NOT EXISTS 'ai';
