-- Run once on the host machine. Change the password first.
CREATE USER IF NOT EXISTS 'bookstore'@'%' IDENTIFIED BY 'change_me';
GRANT SELECT, INSERT, UPDATE, DELETE ON library_system.* TO 'bookstore'@'%';
FLUSH PRIVILEGES;
