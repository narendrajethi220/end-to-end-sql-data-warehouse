/*
===============================================================================
Script:     create_error_log.sql
Purpose:    Create the database and table used to store pipeline errors.
===============================================================================
*/

CREATE DATABASE IF NOT EXISTS error_db;

USE error_db;

CREATE TABLE IF NOT EXISTS error_log (
    error_id        BIGINT AUTO_INCREMENT PRIMARY KEY,
    error_code      INT,
    error_message   TEXT NOT NULL,
    error_source    VARCHAR(255),
    error_timestamp DATETIME DEFAULT CURRENT_TIMESTAMP,

    INDEX idx_error_source (error_source),
    INDEX idx_error_timestamp (error_timestamp)
);
