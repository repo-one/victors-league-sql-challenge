-- =====================================================================
-- Victors League - The Business of Football
-- File 00: create the training database
--
-- Run this file on its own, connected to any other database (for
-- example postgres). create database cannot run inside a transaction,
-- so in DBeaver use auto-commit mode.
--
-- The ICU en-GB collation makes accented club names sort the same way
-- on Windows, macOS and Linux.
--
-- It fails if victors_league already exists, and changes nothing.
-- Then connect to victors_league and run files 01 to 09 in order.
-- =====================================================================

create database victors_league
    template template0
    encoding 'UTF8'
    locale_provider icu
    icu_locale 'en-GB';
