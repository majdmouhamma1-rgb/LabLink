-- Import once in an empty hosted MySQL 8 database. Times are UTC Unix seconds.
SET NAMES utf8mb4;
CREATE TABLE users (
 id INT AUTO_INCREMENT PRIMARY KEY, name VARCHAR(70) NOT NULL,
 email VARCHAR(190) UNIQUE NOT NULL, password_hash VARCHAR(255) NOT NULL,
 role ENUM('student','attendant','admin') NOT NULL DEFAULT 'student'
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE sessions (
 digest CHAR(64) PRIMARY KEY, uid INT NOT NULL, expires BIGINT NOT NULL,
 FOREIGN KEY(uid) REFERENCES users(id), INDEX(expires)
) ENGINE=InnoDB;
CREATE TABLE challenges (id CHAR(32) PRIMARY KEY, answer VARCHAR(255) NOT NULL, expires BIGINT NOT NULL, INDEX(expires)) ENGINE=InnoDB;
CREATE TABLE verification (email VARCHAR(190) PRIMARY KEY, code_hash VARCHAR(255) NOT NULL, expires BIGINT NOT NULL, attempts INT DEFAULT 0) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE categories (id INT AUTO_INCREMENT PRIMARY KEY,name VARCHAR(80) UNIQUE NOT NULL) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE labs (id INT AUTO_INCREMENT PRIMARY KEY,name VARCHAR(100) UNIQUE NOT NULL, capacity INT NOT NULL CHECK(capacity>0)) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
INSERT INTO categories(name) VALUES ('Electronics'),('Robotics'),('Fabrication'),('Media');
INSERT INTO labs(name,capacity) VALUES ('Circuit Lab / A1',4),('Robotics / B2',3),('Maker Space / C1',2),('Media Studio / D3',3);
CREATE TABLE equipment (
 id INT AUTO_INCREMENT PRIMARY KEY, owner INT NOT NULL, category INT NOT NULL, lab INT NOT NULL,
 name VARCHAR(100) NOT NULL, specs VARCHAR(500) NOT NULL, stock INT NOT NULL CHECK(stock>=0),
 FOREIGN KEY(owner) REFERENCES users(id), FOREIGN KEY(category) REFERENCES categories(id), FOREIGN KEY(lab) REFERENCES labs(id)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4;
CREATE TABLE windows_open (item INT NOT NULL, start_at BIGINT NOT NULL,end_at BIGINT NOT NULL,
 PRIMARY KEY(item,start_at), FOREIGN KEY(item) REFERENCES equipment(id), CHECK(end_at>start_at)) ENGINE=InnoDB;
CREATE TABLE loans (
 id INT AUTO_INCREMENT PRIMARY KEY, student INT NOT NULL,item INT NOT NULL,
 start_at BIGINT NOT NULL,end_at BIGINT NOT NULL, qty INT NOT NULL CHECK(qty>0),
 status ENUM('reserved','active','returned','cancelled','missed') NOT NULL DEFAULT 'reserved',
 picked_at BIGINT, returned_at BIGINT, CHECK(end_at>start_at),
 FOREIGN KEY(student) REFERENCES users(id), FOREIGN KEY(item) REFERENCES equipment(id),
 INDEX(status,end_at), INDEX(student,start_at)
) ENGINE=InnoDB;
CREATE TABLE reminders (loan_id INT NOT NULL,uid INT NOT NULL,kind ENUM('pickup','return') NOT NULL,
 due BIGINT NOT NULL,sent BIGINT, PRIMARY KEY(loan_id,uid,kind),INDEX(sent,due),
 FOREIGN KEY(loan_id) REFERENCES loans(id), FOREIGN KEY(uid) REFERENCES users(id)) ENGINE=InnoDB;
CREATE TABLE schedule_guard (id INT PRIMARY KEY) ENGINE=InnoDB;
INSERT INTO schedule_guard VALUES(1);
