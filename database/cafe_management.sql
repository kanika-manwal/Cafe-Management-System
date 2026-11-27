CREATE DATABASE IF NOT EXISTS cafe_management_portal CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE cafe_management_portal;

CREATE TABLE IF NOT EXISTS categories (
 category_id INT AUTO_INCREMENT PRIMARY KEY,
 category_name VARCHAR(80) NOT NULL UNIQUE
);
CREATE TABLE IF NOT EXISTS customers (
 customer_id INT AUTO_INCREMENT PRIMARY KEY,
 customer_name VARCHAR(120) NOT NULL,
 phone VARCHAR(25) UNIQUE,
 email VARCHAR(140) UNIQUE,
 created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
CREATE TABLE IF NOT EXISTS employees (
 employee_id INT AUTO_INCREMENT PRIMARY KEY,
 employee_name VARCHAR(120) NOT NULL,
 role VARCHAR(60) NOT NULL,
 phone VARCHAR(25),
 monthly_salary DECIMAL(12,2) NOT NULL DEFAULT 0,
 active BOOLEAN NOT NULL DEFAULT TRUE,
 created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
CREATE TABLE IF NOT EXISTS app_users (
 user_id BIGINT AUTO_INCREMENT PRIMARY KEY,
 username VARCHAR(120) NOT NULL UNIQUE,
 password_salt VARCHAR(64) NOT NULL,
 password_hash VARCHAR(128) NOT NULL,
 user_role ENUM('OWNER','EMPLOYEE','CUSTOMER') NOT NULL,
 customer_id INT NULL,
 employee_id INT NULL,
 active BOOLEAN NOT NULL DEFAULT TRUE,
 created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
 CONSTRAINT fk_user_customer FOREIGN KEY(customer_id) REFERENCES customers(customer_id) ON DELETE CASCADE,
 CONSTRAINT fk_user_employee FOREIGN KEY(employee_id) REFERENCES employees(employee_id) ON DELETE CASCADE,
 UNIQUE KEY uq_user_customer(customer_id), UNIQUE KEY uq_user_employee(employee_id)
);
CREATE TABLE IF NOT EXISTS menu_items (
 item_id INT AUTO_INCREMENT PRIMARY KEY,
 category_id INT NOT NULL,
 item_name VARCHAR(120) NOT NULL,
 description VARCHAR(255),
 price DECIMAL(10,2) NOT NULL,
 is_available BOOLEAN NOT NULL DEFAULT TRUE,
 created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
 CONSTRAINT fk_menu_category FOREIGN KEY(category_id) REFERENCES categories(category_id),
 UNIQUE KEY uq_menu_item_category(item_name,category_id)
);
CREATE TABLE IF NOT EXISTS offers (
 offer_id INT AUTO_INCREMENT PRIMARY KEY,
 offer_title VARCHAR(120) NOT NULL,
 offer_description VARCHAR(255),
 discount_percent DECIMAL(5,2) NOT NULL,
 start_date DATE NOT NULL,
 end_date DATE NOT NULL,
 active BOOLEAN NOT NULL DEFAULT TRUE,
 created_by BIGINT NULL,
 created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
 FOREIGN KEY(created_by) REFERENCES app_users(user_id) ON DELETE SET NULL
);
CREATE TABLE IF NOT EXISTS orders (
 order_id BIGINT AUTO_INCREMENT PRIMARY KEY,
 customer_id INT NULL,
 order_date DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
 order_status ENUM('NEW','PREPARING','READY','COMPLETED','CANCELLED') NOT NULL DEFAULT 'NEW',
 order_type ENUM('DINE_IN','TAKEAWAY','PICKUP') NOT NULL DEFAULT 'TAKEAWAY',
 subtotal DECIMAL(12,2) NOT NULL DEFAULT 0,
 discount DECIMAL(12,2) NOT NULL DEFAULT 0,
 tax DECIMAL(12,2) NOT NULL DEFAULT 0,
 total_amount DECIMAL(12,2) NOT NULL DEFAULT 0,
 payment_method ENUM('CASH','UPI','CARD','UNPAID') NOT NULL DEFAULT 'UNPAID',
 payment_status ENUM('PAID','PENDING','REFUNDED') NOT NULL DEFAULT 'PENDING',
 FOREIGN KEY(customer_id) REFERENCES customers(customer_id) ON DELETE SET NULL,
 INDEX idx_orders_date(order_date), INDEX idx_orders_status(order_status), INDEX idx_orders_customer(customer_id)
);
CREATE TABLE IF NOT EXISTS order_items (
 order_item_id BIGINT AUTO_INCREMENT PRIMARY KEY,
 order_id BIGINT NOT NULL,
 item_id INT NOT NULL,
 quantity INT NOT NULL,
 unit_price DECIMAL(10,2) NOT NULL,
 line_total DECIMAL(12,2) NOT NULL,
 FOREIGN KEY(order_id) REFERENCES orders(order_id) ON DELETE CASCADE,
 FOREIGN KEY(item_id) REFERENCES menu_items(item_id)
);
CREATE TABLE IF NOT EXISTS ingredients (
 ingredient_id INT AUTO_INCREMENT PRIMARY KEY,
 ingredient_name VARCHAR(120) NOT NULL UNIQUE,
 unit VARCHAR(30) NOT NULL DEFAULT 'unit',
 quantity_on_hand DECIMAL(12,3) NOT NULL DEFAULT 0,
 reorder_level DECIMAL(12,3) NOT NULL DEFAULT 0,
 unit_cost DECIMAL(12,2) NOT NULL DEFAULT 0,
 updated_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP
);
CREATE TABLE IF NOT EXISTS vendors (
 vendor_id INT AUTO_INCREMENT PRIMARY KEY,
 vendor_name VARCHAR(120) NOT NULL,
 phone VARCHAR(25), email VARCHAR(140), address VARCHAR(255)
);
CREATE TABLE IF NOT EXISTS expenses (
 expense_id BIGINT AUTO_INCREMENT PRIMARY KEY,
 expense_date DATE NOT NULL,
 category VARCHAR(80) NOT NULL,
 description VARCHAR(255),
 amount DECIMAL(12,2) NOT NULL,
 vendor_id INT NULL,
 FOREIGN KEY(vendor_id) REFERENCES vendors(vendor_id) ON DELETE SET NULL
);
CREATE TABLE IF NOT EXISTS attendance (
 attendance_id BIGINT AUTO_INCREMENT PRIMARY KEY,
 employee_id INT NOT NULL,
 check_in DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
 check_out DATETIME NULL,
 FOREIGN KEY(employee_id) REFERENCES employees(employee_id)
);
CREATE TABLE IF NOT EXISTS ml_predictions (
 prediction_id BIGINT AUTO_INCREMENT PRIMARY KEY,
 model_name VARCHAR(100) NOT NULL,
 input_rows INT NOT NULL,
 result_json JSON NOT NULL,
 metrics_json JSON NULL,
 created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
CREATE TABLE IF NOT EXISTS customer_face_templates (
 customer_id INT PRIMARY KEY,
 embedding_json JSON NOT NULL,
 consent_given BOOLEAN NOT NULL DEFAULT FALSE,
 consent_at DATETIME NULL,
 active BOOLEAN NOT NULL DEFAULT TRUE,
 profile_image_base64 MEDIUMTEXT NULL,
 last_recognized_at DATETIME NULL,
 FOREIGN KEY(customer_id) REFERENCES customers(customer_id) ON DELETE CASCADE
);
CREATE TABLE IF NOT EXISTS face_recognition_events (
 event_id BIGINT AUTO_INCREMENT PRIMARY KEY,
 customer_id INT NOT NULL,
 event_type ENUM('REGISTERED','RECOGNIZED','DELETED') NOT NULL,
 match_score DECIMAL(7,5) NULL,
 event_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
 FOREIGN KEY(customer_id) REFERENCES customers(customer_id) ON DELETE CASCADE,
 INDEX idx_face_event_customer(customer_id), INDEX idx_face_event_date(event_at)
);

INSERT IGNORE INTO categories(category_name) VALUES ('Coffee'),('Tea'),('Cold Beverages'),('Food'),('Desserts'),('Snacks');
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available)
SELECT category_id,'Cappuccino','Espresso with steamed milk and foam',149.00,TRUE FROM categories WHERE category_name='Coffee';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available)
SELECT category_id,'Cafe Latte','Smooth espresso with steamed milk',159.00,TRUE FROM categories WHERE category_name='Coffee';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available)
SELECT category_id,'Americano','Espresso with hot water',119.00,TRUE FROM categories WHERE category_name='Coffee';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available)
SELECT category_id,'Cold Coffee','Chilled coffee blended with milk',179.00,TRUE FROM categories WHERE category_name='Cold Beverages';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available)
SELECT category_id,'Chocolate Brownie','Warm chocolate brownie',99.00,TRUE FROM categories WHERE category_name='Desserts';
INSERT IGNORE INTO ingredients(ingredient_name,unit,quantity_on_hand,reorder_level,unit_cost) VALUES
('Coffee beans','kg',10,2,650),('Milk','litre',25,5,60),('Sugar','kg',8,2,48),('Chocolate','kg',5,1,320),('Paper cups','pieces',500,100,2);


-- Expanded Cafe & Co. sample menu
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Espresso','Freshly prepared espresso from Cafe & Co.',89,TRUE FROM categories WHERE category_name='Coffee';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Americano','Freshly prepared americano from Cafe & Co.',119,TRUE FROM categories WHERE category_name='Coffee';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Cappuccino','Freshly prepared cappuccino from Cafe & Co.',149,TRUE FROM categories WHERE category_name='Coffee';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Cafe Latte','Freshly prepared cafe latte from Cafe & Co.',159,TRUE FROM categories WHERE category_name='Coffee';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Mocha','Freshly prepared mocha from Cafe & Co.',179,TRUE FROM categories WHERE category_name='Coffee';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Cold Coffee','Freshly prepared cold coffee from Cafe & Co.',179,TRUE FROM categories WHERE category_name='Cold Beverages';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Iced Latte','Freshly prepared iced latte from Cafe & Co.',169,TRUE FROM categories WHERE category_name='Cold Beverages';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Masala Chai','Freshly prepared masala chai from Cafe & Co.',69,TRUE FROM categories WHERE category_name='Tea';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Green Tea','Freshly prepared green tea from Cafe & Co.',79,TRUE FROM categories WHERE category_name='Tea';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Veg Sandwich','Freshly prepared veg sandwich from Cafe & Co.',129,TRUE FROM categories WHERE category_name='Food';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Paneer Wrap','Freshly prepared paneer wrap from Cafe & Co.',169,TRUE FROM categories WHERE category_name='Food';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Margherita Pizza','Freshly prepared margherita pizza from Cafe & Co.',229,TRUE FROM categories WHERE category_name='Food';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Pasta Alfredo','Freshly prepared pasta alfredo from Cafe & Co.',249,TRUE FROM categories WHERE category_name='Food';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'French Fries','Freshly prepared french fries from Cafe & Co.',99,TRUE FROM categories WHERE category_name='Snacks';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Garlic Bread','Freshly prepared garlic bread from Cafe & Co.',119,TRUE FROM categories WHERE category_name='Snacks';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Chocolate Brownie','Freshly prepared chocolate brownie from Cafe & Co.',109,TRUE FROM categories WHERE category_name='Desserts';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Cheesecake','Freshly prepared cheesecake from Cafe & Co.',159,TRUE FROM categories WHERE category_name='Desserts';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Blueberry Muffin','Freshly prepared blueberry muffin from Cafe & Co.',89,TRUE FROM categories WHERE category_name='Desserts';

CREATE TABLE IF NOT EXISTS inventory_movements (
 movement_id BIGINT AUTO_INCREMENT PRIMARY KEY,
 ingredient_id INT NOT NULL,
 movement_type ENUM('IN','OUT','ADJUSTMENT') NOT NULL,
 quantity DECIMAL(12,3) NOT NULL,
 note VARCHAR(255),
 created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
 FOREIGN KEY (ingredient_id) REFERENCES ingredients(ingredient_id)
);
CREATE TABLE IF NOT EXISTS customer_loyalty (
 customer_id INT PRIMARY KEY,
 points_balance INT NOT NULL DEFAULT 0,
 lifetime_points INT NOT NULL DEFAULT 0,
 tier ENUM('BRONZE','SILVER','GOLD') NOT NULL DEFAULT 'BRONZE',
 FOREIGN KEY(customer_id) REFERENCES customers(customer_id) ON DELETE CASCADE
);
CREATE TABLE IF NOT EXISTS demo_seed_log (
 seed_key VARCHAR(80) PRIMARY KEY,
 imported_rows INT NOT NULL,
 imported_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
INSERT IGNORE INTO ingredients(ingredient_name,unit,quantity_on_hand,reorder_level,unit_cost) VALUES
('Tea leaves','kg',4,1,420),('Bread','loaves',30,8,38),('Paneer','kg',8,2,340),('Potatoes','kg',20,5,32),('Flour','kg',18,5,42),('Cheese','kg',6,2,390),('Cocoa','kg',3,1,280),('Eggs','pieces',180,40,7);
INSERT IGNORE INTO vendors(vendor_name,phone,email,address) VALUES
('Dehradun Dairy Supply','9876500101','sales@dairy-demo.example','Dehradun, Uttarakhand'),
('Mountain Coffee Traders','9876500102','beans@coffee-demo.example','Dehradun, Uttarakhand'),
('Fresh Basket Foods','9876500103','orders@fresh-demo.example','Dehradun, Uttarakhand');


-- Expanded Cafe & Co. sample menu
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Espresso','Freshly prepared espresso from Cafe & Co.',89,TRUE FROM categories WHERE category_name='Coffee';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Americano','Freshly prepared americano from Cafe & Co.',119,TRUE FROM categories WHERE category_name='Coffee';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Cappuccino','Freshly prepared cappuccino from Cafe & Co.',149,TRUE FROM categories WHERE category_name='Coffee';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Cafe Latte','Freshly prepared cafe latte from Cafe & Co.',159,TRUE FROM categories WHERE category_name='Coffee';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Mocha','Freshly prepared mocha from Cafe & Co.',179,TRUE FROM categories WHERE category_name='Coffee';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Cold Coffee','Freshly prepared cold coffee from Cafe & Co.',179,TRUE FROM categories WHERE category_name='Cold Beverages';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Iced Latte','Freshly prepared iced latte from Cafe & Co.',169,TRUE FROM categories WHERE category_name='Cold Beverages';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Masala Chai','Freshly prepared masala chai from Cafe & Co.',69,TRUE FROM categories WHERE category_name='Tea';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Green Tea','Freshly prepared green tea from Cafe & Co.',79,TRUE FROM categories WHERE category_name='Tea';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Veg Sandwich','Freshly prepared veg sandwich from Cafe & Co.',129,TRUE FROM categories WHERE category_name='Food';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Paneer Wrap','Freshly prepared paneer wrap from Cafe & Co.',169,TRUE FROM categories WHERE category_name='Food';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Margherita Pizza','Freshly prepared margherita pizza from Cafe & Co.',229,TRUE FROM categories WHERE category_name='Food';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Pasta Alfredo','Freshly prepared pasta alfredo from Cafe & Co.',249,TRUE FROM categories WHERE category_name='Food';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'French Fries','Freshly prepared french fries from Cafe & Co.',99,TRUE FROM categories WHERE category_name='Snacks';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Garlic Bread','Freshly prepared garlic bread from Cafe & Co.',119,TRUE FROM categories WHERE category_name='Snacks';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Chocolate Brownie','Freshly prepared chocolate brownie from Cafe & Co.',109,TRUE FROM categories WHERE category_name='Desserts';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Cheesecake','Freshly prepared cheesecake from Cafe & Co.',159,TRUE FROM categories WHERE category_name='Desserts';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Blueberry Muffin','Freshly prepared blueberry muffin from Cafe & Co.',89,TRUE FROM categories WHERE category_name='Desserts';

CREATE TABLE IF NOT EXISTS inventory_movements (
 movement_id BIGINT AUTO_INCREMENT PRIMARY KEY,
 ingredient_id INT NOT NULL,
 movement_type ENUM('IN','OUT','ADJUSTMENT') NOT NULL,
 quantity DECIMAL(12,3) NOT NULL,
 note VARCHAR(255),
 created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
 FOREIGN KEY (ingredient_id) REFERENCES ingredients(ingredient_id)
);
CREATE TABLE IF NOT EXISTS customer_loyalty (
 customer_id INT PRIMARY KEY,
 points_balance INT NOT NULL DEFAULT 0,
 lifetime_points INT NOT NULL DEFAULT 0,
 tier ENUM('BRONZE','SILVER','GOLD') NOT NULL DEFAULT 'BRONZE',
 FOREIGN KEY(customer_id) REFERENCES customers(customer_id) ON DELETE CASCADE
);
CREATE TABLE IF NOT EXISTS demo_seed_log (
 seed_key VARCHAR(80) PRIMARY KEY,
 imported_rows INT NOT NULL,
 imported_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
INSERT IGNORE INTO ingredients(ingredient_name,unit,quantity_on_hand,reorder_level,unit_cost) VALUES
('Tea leaves','kg',4,1,420),('Bread','loaves',30,8,38),('Paneer','kg',8,2,340),('Potatoes','kg',20,5,32),('Flour','kg',18,5,42),('Cheese','kg',6,2,390),('Cocoa','kg',3,1,280),('Eggs','pieces',180,40,7);
INSERT IGNORE INTO vendors(vendor_name,phone,email,address) VALUES
('Dehradun Dairy Supply','9876500101','sales@dairy-demo.example','Dehradun, Uttarakhand'),
('Mountain Coffee Traders','9876500102','beans@coffee-demo.example','Dehradun, Uttarakhand'),
('Fresh Basket Foods','9876500103','orders@fresh-demo.example','Dehradun, Uttarakhand');


-- Expanded Cafe & Co. sample menu
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Espresso','Freshly prepared espresso from Cafe & Co.',89,TRUE FROM categories WHERE category_name='Coffee';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Americano','Freshly prepared americano from Cafe & Co.',119,TRUE FROM categories WHERE category_name='Coffee';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Cappuccino','Freshly prepared cappuccino from Cafe & Co.',149,TRUE FROM categories WHERE category_name='Coffee';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Cafe Latte','Freshly prepared cafe latte from Cafe & Co.',159,TRUE FROM categories WHERE category_name='Coffee';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Mocha','Freshly prepared mocha from Cafe & Co.',179,TRUE FROM categories WHERE category_name='Coffee';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Cold Coffee','Freshly prepared cold coffee from Cafe & Co.',179,TRUE FROM categories WHERE category_name='Cold Beverages';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Iced Latte','Freshly prepared iced latte from Cafe & Co.',169,TRUE FROM categories WHERE category_name='Cold Beverages';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Masala Chai','Freshly prepared masala chai from Cafe & Co.',69,TRUE FROM categories WHERE category_name='Tea';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Green Tea','Freshly prepared green tea from Cafe & Co.',79,TRUE FROM categories WHERE category_name='Tea';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Veg Sandwich','Freshly prepared veg sandwich from Cafe & Co.',129,TRUE FROM categories WHERE category_name='Food';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Paneer Wrap','Freshly prepared paneer wrap from Cafe & Co.',169,TRUE FROM categories WHERE category_name='Food';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Margherita Pizza','Freshly prepared margherita pizza from Cafe & Co.',229,TRUE FROM categories WHERE category_name='Food';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Pasta Alfredo','Freshly prepared pasta alfredo from Cafe & Co.',249,TRUE FROM categories WHERE category_name='Food';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'French Fries','Freshly prepared french fries from Cafe & Co.',99,TRUE FROM categories WHERE category_name='Snacks';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Garlic Bread','Freshly prepared garlic bread from Cafe & Co.',119,TRUE FROM categories WHERE category_name='Snacks';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Chocolate Brownie','Freshly prepared chocolate brownie from Cafe & Co.',109,TRUE FROM categories WHERE category_name='Desserts';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Cheesecake','Freshly prepared cheesecake from Cafe & Co.',159,TRUE FROM categories WHERE category_name='Desserts';
INSERT IGNORE INTO menu_items(category_id,item_name,description,price,is_available) SELECT category_id,'Blueberry Muffin','Freshly prepared blueberry muffin from Cafe & Co.',89,TRUE FROM categories WHERE category_name='Desserts';

CREATE TABLE IF NOT EXISTS inventory_movements (
 movement_id BIGINT AUTO_INCREMENT PRIMARY KEY,
 ingredient_id INT NOT NULL,
 movement_type ENUM('IN','OUT','ADJUSTMENT') NOT NULL,
 quantity DECIMAL(12,3) NOT NULL,
 note VARCHAR(255),
 created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
 FOREIGN KEY (ingredient_id) REFERENCES ingredients(ingredient_id)
);
CREATE TABLE IF NOT EXISTS customer_loyalty (
 customer_id INT PRIMARY KEY,
 points_balance INT NOT NULL DEFAULT 0,
 lifetime_points INT NOT NULL DEFAULT 0,
 tier ENUM('BRONZE','SILVER','GOLD') NOT NULL DEFAULT 'BRONZE',
 FOREIGN KEY(customer_id) REFERENCES customers(customer_id) ON DELETE CASCADE
);
CREATE TABLE IF NOT EXISTS demo_seed_log (
 seed_key VARCHAR(80) PRIMARY KEY,
 imported_rows INT NOT NULL,
 imported_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP
);
INSERT IGNORE INTO ingredients(ingredient_name,unit,quantity_on_hand,reorder_level,unit_cost) VALUES
('Tea leaves','kg',4,1,420),('Bread','loaves',30,8,38),('Paneer','kg',8,2,340),('Potatoes','kg',20,5,32),('Flour','kg',18,5,42),('Cheese','kg',6,2,390),('Cocoa','kg',3,1,280),('Eggs','pieces',180,40,7);
INSERT IGNORE INTO vendors(vendor_name,phone,email,address) VALUES
('Dehradun Dairy Supply','9876500101','sales@dairy-demo.example','Dehradun, Uttarakhand'),
('Mountain Coffee Traders','9876500102','beans@coffee-demo.example','Dehradun, Uttarakhand'),
('Fresh Basket Foods','9876500103','orders@fresh-demo.example','Dehradun, Uttarakhand');

CREATE TABLE IF NOT EXISTS cafe_tables (
 table_id INT AUTO_INCREMENT PRIMARY KEY,
 table_number VARCHAR(20) NOT NULL UNIQUE,
 seating_capacity INT NOT NULL DEFAULT 2,
 table_status ENUM('AVAILABLE','OCCUPIED','RESERVED','CLEANING') NOT NULL DEFAULT 'AVAILABLE'
);
CREATE TABLE IF NOT EXISTS reservations (
 reservation_id BIGINT AUTO_INCREMENT PRIMARY KEY,
 customer_id INT NOT NULL,
 table_id INT NULL,
 reservation_time DATETIME NOT NULL,
 party_size INT NOT NULL,
 reservation_status ENUM('REQUESTED','CONFIRMED','CANCELLED','COMPLETED') NOT NULL DEFAULT 'REQUESTED',
 notes VARCHAR(255),
 created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
 FOREIGN KEY(customer_id) REFERENCES customers(customer_id) ON DELETE CASCADE,
 FOREIGN KEY(table_id) REFERENCES cafe_tables(table_id) ON DELETE SET NULL
);
CREATE TABLE IF NOT EXISTS customer_messages (
 message_id BIGINT AUTO_INCREMENT PRIMARY KEY,
 customer_id INT NOT NULL,
 subject VARCHAR(120) NOT NULL,
 message_text TEXT NOT NULL,
 message_status ENUM('NEW','READ','RESOLVED') NOT NULL DEFAULT 'NEW',
 created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
 FOREIGN KEY(customer_id) REFERENCES customers(customer_id) ON DELETE CASCADE
);
CREATE TABLE IF NOT EXISTS customer_reviews (
 review_id BIGINT AUTO_INCREMENT PRIMARY KEY,
 customer_id INT NOT NULL,
 order_id BIGINT NULL,
 rating TINYINT NOT NULL,
 review_text VARCHAR(500),
 created_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
 FOREIGN KEY(customer_id) REFERENCES customers(customer_id) ON DELETE CASCADE,
 FOREIGN KEY(order_id) REFERENCES orders(order_id) ON DELETE SET NULL,
 CHECK (rating BETWEEN 1 AND 5)
);
INSERT IGNORE INTO cafe_tables(table_number,seating_capacity,table_status) VALUES
('T01',2,'AVAILABLE'),('T02',2,'AVAILABLE'),('T03',2,'AVAILABLE'),('T04',4,'AVAILABLE'),
('T05',4,'AVAILABLE'),('T06',4,'AVAILABLE'),('T07',4,'AVAILABLE'),('T08',6,'AVAILABLE'),
('T09',6,'AVAILABLE'),('T10',2,'AVAILABLE'),('T11',4,'AVAILABLE'),('T12',8,'AVAILABLE');

-- Face recognition visibility and audit migration (safe to rerun on MySQL 8.0.29+/9.x)
ALTER TABLE customer_face_templates ADD COLUMN IF NOT EXISTS profile_image_base64 MEDIUMTEXT NULL;
ALTER TABLE customer_face_templates ADD COLUMN IF NOT EXISTS last_recognized_at DATETIME NULL;
CREATE TABLE IF NOT EXISTS face_recognition_events (
 event_id BIGINT AUTO_INCREMENT PRIMARY KEY, customer_id INT NOT NULL,
 event_type ENUM('REGISTERED','RECOGNIZED','DELETED') NOT NULL, match_score DECIMAL(7,5) NULL,
 event_at TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
 FOREIGN KEY(customer_id) REFERENCES customers(customer_id) ON DELETE CASCADE,
 INDEX idx_face_event_customer(customer_id), INDEX idx_face_event_date(event_at)
);

