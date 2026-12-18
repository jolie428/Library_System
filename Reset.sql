-- Wipes the whole schema. Never run on the shared host without telling the group.

USE library_system;

DROP TRIGGER IF EXISTS order_confirm;
DROP TRIGGER IF EXISTS lock_order;
DROP TRIGGER IF EXISTS books_reorder;
DROP TRIGGER IF EXISTS books_notnegative;
DROP TRIGGER IF EXISTS check_stock_update;
DROP TRIGGER IF EXISTS check_stock_insert;

DROP TABLE IF EXISTS sales_order_details;
DROP TABLE IF EXISTS sales_orders;
DROP TABLE IF EXISTS publisher_orders;
DROP TABLE IF EXISTS cart_items;
DROP TABLE IF EXISTS shopping_carts;
DROP TABLE IF EXISTS users;
DROP TABLE IF EXISTS book_authors;
DROP TABLE IF EXISTS books;
DROP TABLE IF EXISTS authors;
DROP TABLE IF EXISTS publishers;
