/*
  DESTRUCTIVE RESET SCRIPT.
  This permanently deletes the IskoRollInventory database and all its data.
  Run ONLY if you are starting fresh and do not need anything currently in it.
*/
USE master;
GO

IF DB_ID(N'IskoRollInventory') IS NOT NULL
BEGIN
    ALTER DATABASE IskoRollInventory SET SINGLE_USER WITH ROLLBACK IMMEDIATE;
    DROP DATABASE IskoRollInventory;
END;
GO

CREATE DATABASE IskoRollInventory;
GO
