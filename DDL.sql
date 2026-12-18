-- run only once on an empty database

CREATE DATABASE IF NOT EXISTS library_system;
USE library_system;

-- publishers 
Create table publishers(
    publisher_id int AUTO_INCREMENT,
    name varchar(255) UNIQUE not null,
    address varchar(255) not null,
    phone varchar(255) not null,
    PRIMARY KEY(publisher_id)
);

-- authors
create table authors (
    author_id int AUTO_INCREMENT,
    name varchar(255) not null,
    PRIMARY KEY(author_id)
);

-- books
create table books(
    isbn varchar(13) check (isbn REGEXP '^[0-9]{13}$'),
    title varchar(255) not null,
    publisher_id int not null, 
    publication_year year not null,
    price decimal(8,2) not null check (price>0),
    category enum('Science', 'Art', 'Religion', 'History', 'Geography') not null,
    stock int not null default 0 check( stock>=0), 
    threshold int not null check(threshold>=0),
    PRIMARY KEY(isbn),
    FOREIGN KEY(publisher_id) REFERENCES publishers(publisher_id)
);

-- book_authors
create table book_authors(
    isbn varchar(13) not null,
    author_id int not null,
    PRIMARY KEY(isbn, author_id),
    FOREIGN KEY(isbn) references books(isbn) on delete cascade,
    FOREIGN KEY (author_id) REFERENCES authors(author_id)
);

-- users
CREATE TABLE users ( 
    user_id int AUTO_INCREMENT PRIMARY KEY, 
    username varchar (255) NOT NULL UNIQUE, 
    password_hash varchar (255) NOT NULL, 
    first_name varchar (255) NOT NULL, 
    last_name varchar (255) NOT NULL, 
    email varchar (255) NOT NULL UNIQUE, 
    phone varchar (255) NOT NULL, 
    shipping_address varchar (255) NOT NULL, 
    role ENUM ('admin' , 'customer') NOT NULL DEFAULT 'customer' 
);

-- shopping_carts
CREATE TABLE shopping_carts( 
    cart_id int AUTO_INCREMENT PRIMARY KEY, 
    user_id int NOT NULL UNIQUE, 
    FOREIGN KEY (user_id) REFERENCES users(user_id) 
);

-- cart_items
CREATE TABLE cart_items( 
    cart_id int NOT NULL, 
    isbn varchar (13) NOT NULL, 
    quantity int NOT NULL CHECK (quantity >0), 
    PRIMARY KEY (cart_id, isbn), 
    FOREIGN KEY (cart_id) REFERENCES shopping_carts (cart_id) ON DELETE CASCADE, 
    FOREIGN KEY (isbn) REFERENCES books(isbn) 
);

DELIMITER //
CREATE TRIGGER check_stock_insert
BEFORE INSERT ON cart_items
FOR EACH ROW
BEGIN
    -- Check that the book exists
    IF NOT EXISTS (SELECT 1 FROM books WHERE isbn = NEW.isbn) THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Book does not exist';
    END IF;

    -- Reject invalid quantities
    IF NEW.quantity <= 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Quantity must be greater than zero';
    END IF;

    -- Check available stock
    IF NEW.quantity > (SELECT stock FROM books WHERE isbn = NEW.isbn) THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Not enough stock';
    END IF;
END//

CREATE TRIGGER check_stock_update
BEFORE UPDATE ON cart_items
FOR EACH ROW
BEGIN
    IF NOT EXISTS (
        SELECT 1 FROM books WHERE isbn = NEW.isbn
    ) THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Book does not exist';
    END IF;

    IF NEW.quantity <= 0 THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Quantity must be greater than zero';
    END IF;

    IF NEW.quantity > (
        SELECT stock FROM books WHERE isbn = NEW.isbn
    ) THEN
        SIGNAL SQLSTATE '45000'
        SET MESSAGE_TEXT = 'Not enough stock';
    END IF;
END//

DELIMITER ;



-- publisher_orders
create table publisher_orders(
    order_id     int AUTO_INCREMENT primary key,
    isbn         varchar(13) not null,
    quantity     int not null check (quantity > 0),
    order_date   datetime not null default CURRENT_TIMESTAMP,
    status       enum('Pending','Confirmed') not null default 'Pending',
    confirmed_at DATETIME NULL DEFAULT NULL,
    foreign key (isbn) REFERENCES books(isbn)
);

-- sales_orders
CREATE TABLE sales_orders(
    sale_id INT AUTO_INCREMENT PRIMARY KEY,
    user_id INT NOT NULL,
    order_date DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    total_price DECIMAL(10,2) NOT NULL,
    FOREIGN KEY (user_id) REFERENCES users(user_id),
    CONSTRAINT chk_sales_total CHECK (total_price >= 0)
);

-- sales_order_details
CREATE TABLE sales_order_details(
    sale_id INT NOT NULL,
    isbn VARCHAR(13) NOT NULL, 
    quantity INT NOT NULL,
    unit_price DECIMAL(10,2) NOT NULL,
    PRIMARY KEY (sale_id, isbn),
    FOREIGN KEY (sale_id) REFERENCES sales_orders(sale_id),
    FOREIGN KEY (isbn) REFERENCES books(isbn),
    CONSTRAINT chk_details_quantity CHECK (quantity > 0),
    CONSTRAINT chk_details_price CHECK (unit_price >= 0)
);

DELIMITER $$
create trigger books_notnegative 
before update on books
for each row
BEGIN
  IF new.stock < 0 THEN
    signal sqlstate '45000' set message_text = 'stock cannot be negative';
  END IF;
END$$

create trigger books_reorder 
after update on books
for each row
BEGIN
  IF old.stock >= old.threshold and new.stock < new.threshold THEN
    insert into publisher_orders (isbn, quantity) values (new.isbn, 50);
  END IF;
END$$

create trigger lock_order 
before update on publisher_orders
for each row
BEGIN
  IF old.status = 'Confirmed' THEN
    signal sqlstate '45000' set message_text = 'order is already confirmed';
  END IF;
  IF new.status = 'Confirmed' THEN
    set new.confirmed_at = NOW();
  END IF;
END$$

create trigger order_confirm 
after update on publisher_orders
for each row
BEGIN
  IF old.status = 'Pending' AND new.status = 'Confirmed' THEN
    update books set stock = stock + new.quantity where isbn = new.isbn;
  END IF;
END$$

DELIMITER ;