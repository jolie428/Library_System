USE library_system;

-- SETUP (all should succeed)
INSERT INTO publishers (name, address, phone) VALUES ('t_Publisher A', '1 Test St', '0100000001');

INSERT INTO books (isbn, title, publisher_id, publication_year, price, category, stock, threshold) VALUES
('9780000000001', 't_Book One',   (SELECT publisher_id FROM publishers WHERE name='t_Publisher A'), 2020, 20.00, 'Science', 10, 5),
('9780000000002', 't_Book Two',   (SELECT publisher_id FROM publishers WHERE name='t_Publisher A'), 2021, 35.50, 'Art',      6, 5),
('9780000000003', 't_Book Three', (SELECT publisher_id FROM publishers WHERE name='t_Publisher A'), 2022, 15.00, 'History',  3, 0);

INSERT INTO users (username, password_hash, first_name, last_name, email, phone, shipping_address) VALUES
('t_cust1', 'x', 'Test', 'One', 't1@test.com', '011', 'Addr 1'),
('t_cust2', 'x', 'Test', 'Two', 't2@test.com', '012', 'Addr 2');

INSERT INTO users (username, password_hash, first_name, last_name, email, phone, shipping_address, role) VALUES
('t_admin', 'x', 'Test', 'Admin', 'ta@test.com', '013', 'Addr 3', 'admin');

INSERT INTO shopping_carts (user_id) VALUES
((SELECT user_id FROM users WHERE username='t_cust1')),
((SELECT user_id FROM users WHERE username='t_cust2'));

-- 2. BOOKS (each must ERROR)
INSERT INTO books VALUES ('978000000009','t',(SELECT publisher_id FROM publishers WHERE name='t_Publisher A'),2020,10,'Art',1,1);
INSERT INTO books VALUES ('97800000000AB','t',(SELECT publisher_id FROM publishers WHERE name='t_Publisher A'),2020,10,'Art',1,1);
INSERT INTO books VALUES ('9780000000010','t',(SELECT publisher_id FROM publishers WHERE name='t_Publisher A'),2020,0,'Art',1,1);
INSERT INTO books VALUES ('9780000000011','t',(SELECT publisher_id FROM publishers WHERE name='t_Publisher A'),2020,10,'Art',-1,1);
INSERT INTO books VALUES ('9780000000012','t',(SELECT publisher_id FROM publishers WHERE name='t_Publisher A'),2020,10,'Art',1,-1);
INSERT INTO books VALUES ('9780000000013','t',(SELECT publisher_id FROM publishers WHERE name='t_Publisher A'),2020,10,'Fiction',1,1);
INSERT INTO books VALUES ('9780000000014','t',99999,2020,10,'Art',1,1);
INSERT INTO books VALUES ('9780000000001','t',(SELECT publisher_id FROM publishers WHERE name='t_Publisher A'),2020,10,'Art',1,1);
INSERT INTO publishers (name, address, phone) VALUES ('t_Publisher A','x','y');

-- 3. USERS (each must ERROR)
INSERT INTO users (username,password_hash,first_name,last_name,email,phone,shipping_address) VALUES ('t_cust1','x','a','b','new1@test.com','1','a');
INSERT INTO users (username,password_hash,first_name,last_name,email,phone,shipping_address) VALUES ('t_new','x','a','b','t1@test.com','1','a');
INSERT INTO users (username,password_hash,first_name,last_name,email,phone,shipping_address,role) VALUES ('t_new','x','a','b','new2@test.com','1','a','manager');
INSERT INTO users (username,password_hash,first_name,last_name,email,shipping_address) VALUES ('t_new','x','a','b','new3@test.com','a');

-- 4. CART
-- 4.1 ERROR: second cart for the same user
INSERT INTO shopping_carts (user_id) VALUES ((SELECT user_id FROM users WHERE username='t_cust1'));

-- 4.2 SUCCESS (run both together)
INSERT INTO cart_items (cart_id, isbn, quantity) VALUES ((SELECT cart_id FROM shopping_carts WHERE user_id=(SELECT user_id FROM users WHERE username='t_cust1')), '9780000000001', 6);
INSERT INTO cart_items (cart_id, isbn, quantity) VALUES ((SELECT cart_id FROM shopping_carts WHERE user_id=(SELECT user_id FROM users WHERE username='t_cust1')), '9780000000003', 2);

-- 4.3 ERROR Not enough stock
INSERT INTO cart_items (cart_id, isbn, quantity) VALUES ((SELECT cart_id FROM shopping_carts WHERE user_id=(SELECT user_id FROM users WHERE username='t_cust2')), '9780000000001', 11);
-- 4.4 ERROR quantity 0
INSERT INTO cart_items (cart_id, isbn, quantity) VALUES ((SELECT cart_id FROM shopping_carts WHERE user_id=(SELECT user_id FROM users WHERE username='t_cust2')), '9780000000001', 0);
-- 4.5 ERROR book does not exist
INSERT INTO cart_items (cart_id, isbn, quantity) VALUES ((SELECT cart_id FROM shopping_carts WHERE user_id=(SELECT user_id FROM users WHERE username='t_cust2')), '9789999999999', 1);
-- 4.6 ERROR same book twice in one cart
INSERT INTO cart_items (cart_id, isbn, quantity) VALUES ((SELECT cart_id FROM shopping_carts WHERE user_id=(SELECT user_id FROM users WHERE username='t_cust1')), '9780000000001', 1);
-- 4.7 ERROR Not enough stock on update
UPDATE cart_items SET quantity = 999 WHERE isbn='9780000000001';

-- 4.8 CASCADE (run as one batch, last result must be 0)
INSERT INTO cart_items (cart_id, isbn, quantity) VALUES ((SELECT cart_id FROM shopping_carts WHERE user_id=(SELECT user_id FROM users WHERE username='t_cust2')), '9780000000002', 1);
DELETE FROM shopping_carts WHERE user_id=(SELECT user_id FROM users WHERE username='t_cust2');
SELECT COUNT(*) FROM cart_items WHERE isbn='9780000000002';

-- recreate cust2's cart
INSERT INTO shopping_carts (user_id) VALUES ((SELECT user_id FROM users WHERE username='t_cust2'));

-- 5. STOCK TRIGGERS
-- 5.1 ERROR stock cannot be negative
UPDATE books SET stock = -1 WHERE isbn='9780000000001';
-- 5.2 one pending order of 50 expected
UPDATE books SET stock = 4 WHERE isbn='9780000000002';
SELECT * FROM publisher_orders WHERE isbn='9780000000002';
-- 5.3 still 1
UPDATE books SET stock = 3 WHERE isbn='9780000000002';
SELECT COUNT(*) FROM publisher_orders WHERE isbn='9780000000002';
-- 5.4 expect 0
UPDATE books SET price = 36.00 WHERE isbn='9780000000001';
SELECT COUNT(*) FROM publisher_orders WHERE isbn='9780000000001';

-- 6. PUBLISHER ORDERS
-- 6.1 to 6.3 each must ERROR
INSERT INTO publisher_orders (isbn, quantity) VALUES ('9780000000001', 0);
INSERT INTO publisher_orders (isbn, quantity, status) VALUES ('9780000000001', 5, 'Shipped');
INSERT INTO publisher_orders (isbn, quantity) VALUES ('9789999999999', 5);
-- 6.4 confirm: stock must become 53, status Confirmed with a timestamp
UPDATE publisher_orders SET status='Confirmed' WHERE isbn='9780000000002' AND status='Pending';
SELECT stock FROM books WHERE isbn='9780000000002';
SELECT status, confirmed_at FROM publisher_orders WHERE isbn='9780000000002';
-- 6.5 ERROR order is already confirmed
UPDATE publisher_orders SET quantity = 10 WHERE isbn='9780000000002';

-- 7. CHECKOUT SIMULATION (run as one batch)
START TRANSACTION;
INSERT INTO sales_orders (user_id, total_price) VALUES ((SELECT user_id FROM users WHERE username='t_cust1'), 150.00);
SET @sid = LAST_INSERT_ID();
INSERT INTO sales_order_details (sale_id, isbn, quantity, unit_price) VALUES (@sid, '9780000000001', 6, 20.00), (@sid, '9780000000003', 2, 15.00);
UPDATE books SET stock = stock - 6 WHERE isbn='9780000000001';
UPDATE books SET stock = stock - 2 WHERE isbn='9780000000003';
DELETE FROM cart_items WHERE cart_id=(SELECT cart_id FROM shopping_carts WHERE user_id=(SELECT user_id FROM users WHERE username='t_cust1'));
COMMIT;

SELECT isbn, stock FROM books WHERE isbn IN ('9780000000001','9780000000003');
SELECT COUNT(*) FROM publisher_orders WHERE isbn='9780000000001' AND status='Pending';
SELECT COUNT(*) FROM cart_items;
SELECT * FROM sales_order_details;

-- 7b. ROLLBACK TEST (run as one batch, must ERROR, then the select must return 0 rows)
START TRANSACTION;
INSERT INTO sales_orders (sale_id, user_id, total_price) VALUES (8000, (SELECT user_id FROM users WHERE username='t_cust2'), 500.00);
INSERT INTO sales_order_details (sale_id, isbn, quantity, unit_price) VALUES (8000, '9780000000003', 5, 100.00);
UPDATE books SET stock = stock - 5 WHERE isbn='9780000000003';
COMMIT;
SELECT * FROM sales_orders WHERE sale_id=8000;

-- 8. SALES CONSTRAINTS
-- 8.1 SUCCESS (run together)
INSERT INTO sales_orders (sale_id, user_id, order_date, total_price) VALUES
(9001, (SELECT user_id FROM users WHERE username='t_cust1'), '2026-12-01 10:00:00', 20.00),
(9002, (SELECT user_id FROM users WHERE username='t_cust1'), '2026-12-10 15:30:00', 35.50);
INSERT INTO sales_order_details VALUES (9001,'9780000000001',1,20.00), (9002,'9780000000002',1,35.50);

-- 8.2 to 8.11 each must ERROR
INSERT INTO sales_order_details VALUES (9001,'9780000000002',0,10.00);
INSERT INTO sales_order_details VALUES (9001,'9780000000002',1,-5.00);
INSERT INTO sales_order_details VALUES (9001,'9789999999999',1,10.00);
INSERT INTO sales_order_details VALUES (7777,'9780000000002',1,10.00);
INSERT INTO sales_order_details VALUES (9001,'9780000000001',1,20.00);
INSERT INTO sales_orders (user_id, total_price) VALUES ((SELECT user_id FROM users WHERE username='t_cust2'), -1.00);
INSERT INTO sales_orders (user_id, total_price) VALUES (99999, 10.00);
DELETE FROM sales_orders WHERE sale_id=9001;
DELETE FROM users WHERE username='t_cust1';
DELETE FROM books WHERE isbn='9780000000001';

-- 9. TOTAL SALES REPORT
-- 9.1 expect 2 books, 55.50
SELECT SUM(d.quantity) AS books_sold, SUM(d.quantity*d.unit_price) AS total
FROM sales_orders s JOIN sales_order_details d ON s.sale_id=d.sale_id
WHERE s.sale_id IN (9001,9002) AND s.order_date >= '2026-12-01' AND s.order_date < DATE_ADD('2026-12-10', INTERVAL 1 DAY);

-- 9.2 expect 1 book, 35.50
SELECT SUM(d.quantity) AS books_sold, SUM(d.quantity*d.unit_price) AS total
FROM sales_orders s JOIN sales_order_details d ON s.sale_id=d.sale_id
WHERE s.sale_id IN (9001,9002) AND s.order_date >= '2026-12-10' AND s.order_date < DATE_ADD('2026-12-10', INTERVAL 1 DAY);

-- 9.3 the wrong way, expect 0
SELECT COUNT(*) FROM sales_orders WHERE sale_id IN (9001,9002) AND order_date BETWEEN '2026-12-10' AND '2026-12-10';

-- 9.4 expect NULL
SELECT SUM(d.quantity) FROM sales_orders s JOIN sales_order_details d ON s.sale_id=d.sale_id
WHERE s.order_date >= '2020-01-01' AND s.order_date < '2020-01-02';

-- 10. CLEANUP (empties these tables completely, only run before real sample data exists)
DELETE FROM sales_order_details;
DELETE FROM sales_orders;
DELETE FROM cart_items;
DELETE FROM shopping_carts;
DELETE FROM publisher_orders;
DELETE FROM book_authors;
DELETE FROM books WHERE isbn LIKE '978000000000%';
DELETE FROM publishers WHERE name LIKE 't\_%';
DELETE FROM users WHERE username LIKE 't\_%';
ALTER TABLE sales_orders AUTO_INCREMENT = 1;
ALTER TABLE publisher_orders AUTO_INCREMENT = 1;
ALTER TABLE shopping_carts AUTO_INCREMENT = 1;
ALTER TABLE users AUTO_INCREMENT = 1;
ALTER TABLE publishers AUTO_INCREMENT = 1;
