-- ============================================================================
-- SOHA PARTS: SMART AUTOMOTIVE LOGISTICS & COMPATIBILITY ENGINE
-- Master DDL Script (01_schema_ddl.sql) - MySQL 8.0+ (InnoDB, utf8mb4)
-- ============================================================================

DROP DATABASE IF EXISTS soha_parts;
CREATE DATABASE soha_parts CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
USE soha_parts;

-- ----------------------------------------------------------------------------
-- 1. VEHICLES (Araç Kataloğu - BR-02: ISO 3779 VIN Kontrolü)
-- ----------------------------------------------------------------------------
CREATE TABLE Vehicles (
    vehicle_id INT AUTO_INCREMENT PRIMARY KEY,
    vin VARCHAR(17) NOT NULL UNIQUE,
    make VARCHAR(50) NOT NULL,
    model VARCHAR(50) NOT NULL,
    year INT NOT NULL,
    engine_code VARCHAR(20) NOT NULL,
    CONSTRAINT chk_vin_format CHECK (
        CHAR_LENGTH(vin) = 17 
        AND vin REGEXP '^[A-HJ-NPR-Z0-9]{17}$'
    ),
    CONSTRAINT chk_vehicle_year CHECK (year >= 1900)
) ENGINE=InnoDB;

-- ----------------------------------------------------------------------------
-- 2. PARTS (Ana Yedek Parça Kataloğu - BR-01)
-- ----------------------------------------------------------------------------
CREATE TABLE Parts (
    part_id INT AUTO_INCREMENT PRIMARY KEY,
    part_number VARCHAR(50) NOT NULL UNIQUE,
    part_name VARCHAR(100) NOT NULL,
    category VARCHAR(50) NOT NULL,
    unit_price DECIMAL(10, 2) NOT NULL,
    CONSTRAINT chk_part_price CHECK (unit_price >= 0)
) ENGINE=InnoDB;

-- ----------------------------------------------------------------------------
-- 3. CUSTOMERS (B2B Müşteriler / Tamirhaneler - KVKK Uyumlu)
-- ----------------------------------------------------------------------------
CREATE TABLE Customers (
    customer_id INT AUTO_INCREMENT PRIMARY KEY,
    company_name VARCHAR(100) NOT NULL,
    tax_number VARCHAR(11) NOT NULL UNIQUE,
    contact_email VARCHAR(150) NOT NULL UNIQUE,
    phone VARCHAR(20) NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP
) ENGINE=InnoDB;

-- ----------------------------------------------------------------------------
-- 4. OEM_CROSS_REFERENCES (Orijinal OEM ve Muadil Kodları - BR-01)
-- ----------------------------------------------------------------------------
CREATE TABLE OEM_Cross_References (
    cross_ref_id INT AUTO_INCREMENT PRIMARY KEY,
    part_id INT NOT NULL,
    oem_number VARCHAR(50) NOT NULL,
    brand_name VARCHAR(50) NOT NULL,
    CONSTRAINT uq_part_oem UNIQUE (part_id, oem_number),
    CONSTRAINT fk_oem_part FOREIGN KEY (part_id) 
        REFERENCES Parts(part_id) ON DELETE RESTRICT
) ENGINE=InnoDB;

-- ----------------------------------------------------------------------------
-- 5. VEHICLE_PART_COMPATIBILITY (Araç-Parça M:N Junction Tablosu)
-- ----------------------------------------------------------------------------
CREATE TABLE Vehicle_Part_Compatibility (
    compatibility_id INT AUTO_INCREMENT PRIMARY KEY,
    vehicle_id INT NOT NULL,
    part_id INT NOT NULL,
    CONSTRAINT uq_vehicle_part UNIQUE (vehicle_id, part_id),
    CONSTRAINT fk_compat_vehicle FOREIGN KEY (vehicle_id) 
        REFERENCES Vehicles(vehicle_id) ON DELETE RESTRICT,
    CONSTRAINT fk_compat_part FOREIGN KEY (part_id) 
        REFERENCES Parts(part_id) ON DELETE RESTRICT
) ENGINE=InnoDB;

-- ----------------------------------------------------------------------------
-- 6. INVENTORIES (Depo ve Raf Bazlı Fiziksel Stok - BR-06)
-- ----------------------------------------------------------------------------
CREATE TABLE Inventories (
    inventory_id INT AUTO_INCREMENT PRIMARY KEY,
    part_id INT NOT NULL,
    warehouse_code VARCHAR(20) NOT NULL,
    shelf_location VARCHAR(20) NOT NULL,
    quantity INT NOT NULL DEFAULT 0,
    CONSTRAINT uq_part_wh_shelf UNIQUE (part_id, warehouse_code, shelf_location),
    CONSTRAINT chk_inventory_qty CHECK (quantity >= 0),
    CONSTRAINT fk_inv_part FOREIGN KEY (part_id) 
        REFERENCES Parts(part_id) ON DELETE RESTRICT
) ENGINE=InnoDB;

-- ----------------------------------------------------------------------------
-- 7. STOCK_RESERVATIONS (15 Dakikalık Geçici Sepet Kilidi - BR-03)
-- ----------------------------------------------------------------------------
CREATE TABLE Stock_Reservations (
    reservation_id INT AUTO_INCREMENT PRIMARY KEY,
    inventory_id INT NOT NULL,
    customer_id INT NOT NULL,
    reserved_qty INT NOT NULL,
    reserved_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    expires_at DATETIME NOT NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',
    CONSTRAINT chk_res_qty CHECK (reserved_qty > 0),
    CONSTRAINT chk_res_expiry CHECK (expires_at > reserved_at),
    CONSTRAINT chk_res_status CHECK (status IN ('ACTIVE', 'CONSUMED', 'EXPIRED', 'CANCELLED')),
    CONSTRAINT fk_res_inv FOREIGN KEY (inventory_id) 
        REFERENCES Inventories(inventory_id) ON DELETE RESTRICT,
    CONSTRAINT fk_res_cust FOREIGN KEY (customer_id) 
        REFERENCES Customers(customer_id) ON DELETE RESTRICT
) ENGINE=InnoDB;

-- ----------------------------------------------------------------------------
-- 8. ORDERS (Satın Alma Siparişleri)
-- ----------------------------------------------------------------------------
CREATE TABLE Orders (
    order_id INT AUTO_INCREMENT PRIMARY KEY,
    customer_id INT NOT NULL,
    order_number VARCHAR(30) NOT NULL UNIQUE,
    order_date DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    status VARCHAR(20) NOT NULL DEFAULT 'Draft',
    CONSTRAINT chk_order_status CHECK (
        status IN ('Draft', 'Reserved', 'Issued', 'Invoiced', 'Cancelled')
    ),
    CONSTRAINT fk_order_cust FOREIGN KEY (customer_id) 
        REFERENCES Customers(customer_id) ON DELETE RESTRICT
) ENGINE=InnoDB;

-- ----------------------------------------------------------------------------
-- 9. WAYBILLS (Resmi Sevk İrsaliyeleri - BR-04, BR-05, BR-07)
-- ----------------------------------------------------------------------------
CREATE TABLE Waybills (
    waybill_id INT AUTO_INCREMENT PRIMARY KEY,
    order_id INT NOT NULL UNIQUE,
    waybill_no VARCHAR(30) NOT NULL UNIQUE,
    issue_date DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    carrier_vkn VARCHAR(10) NOT NULL,
    plate_number VARCHAR(15) NOT NULL,
    CONSTRAINT chk_carrier_vkn CHECK (CHAR_LENGTH(carrier_vkn) = 10),
    CONSTRAINT fk_waybill_order FOREIGN KEY (order_id) 
        REFERENCES Orders(order_id) ON DELETE RESTRICT
) ENGINE=InnoDB;

-- ----------------------------------------------------------------------------
-- 10. WAYBILL_ITEMS (İrsaliye Satır Kalemleri - Weak Entity & M:N - BR-08)
-- ----------------------------------------------------------------------------
CREATE TABLE Waybill_Items (
    item_id INT AUTO_INCREMENT PRIMARY KEY,
    waybill_id INT NOT NULL,
    part_id INT NOT NULL,
    shipped_quantity INT NOT NULL,
    unit_price DECIMAL(10, 2) NOT NULL,
    vat_rate DECIMAL(4, 2) NOT NULL DEFAULT 0.20,
    CONSTRAINT chk_wi_qty CHECK (shipped_quantity > 0),
    CONSTRAINT chk_wi_price CHECK (unit_price >= 0),
    CONSTRAINT chk_wi_vat CHECK (vat_rate BETWEEN 0 AND 1),
    CONSTRAINT fk_wi_waybill FOREIGN KEY (waybill_id) 
        REFERENCES Waybills(waybill_id) ON DELETE RESTRICT,
    CONSTRAINT fk_wi_part FOREIGN KEY (part_id) 
        REFERENCES Parts(part_id) ON DELETE RESTRICT
) ENGINE=InnoDB;

-- ----------------------------------------------------------------------------
-- 11. STOCK_MOVEMENTS (Denetim ve İade Hareket Defteri - BR-09, BR-10)
-- ----------------------------------------------------------------------------
CREATE TABLE Stock_Movements (
    movement_id INT AUTO_INCREMENT PRIMARY KEY,
    inventory_id INT NOT NULL,
    waybill_id INT NULL,
    movement_type VARCHAR(20) NOT NULL,
    quantity_delta INT NOT NULL,
    reason_code VARCHAR(50) NOT NULL,
    created_at DATETIME NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT chk_sm_type CHECK (movement_type IN ('IN', 'OUT', 'RETURN', 'ADJUST')),
    CONSTRAINT chk_sm_delta CHECK (quantity_delta <> 0),
    CONSTRAINT fk_sm_inv FOREIGN KEY (inventory_id) 
        REFERENCES Inventories(inventory_id) ON DELETE RESTRICT,
    CONSTRAINT fk_sm_waybill FOREIGN KEY (waybill_id) 
        REFERENCES Waybills(waybill_id) ON DELETE RESTRICT
) ENGINE=InnoDB;

-- ============================================================================
-- VIEW: STEVE CONGER KURALI (BR-08 - Dinamik İrsaliye Toplamları)
-- ============================================================================
CREATE VIEW v_waybill_totals AS
SELECT 
    waybill_id,
    SUM(shipped_quantity * unit_price) AS subtotal,
    SUM(shipped_quantity * unit_price * vat_rate) AS vat_total,
    SUM(shipped_quantity * unit_price * (1 + vat_rate)) AS grand_total
FROM Waybill_Items
GROUP BY waybill_id;

-- ============================================================================
-- TRIGGER: BR-09 (Teslim Edilen Sevk İrsaliyeleri Silinemez)
-- ============================================================================
DELIMITER //
CREATE TRIGGER trg_prevent_waybill_delete
BEFORE DELETE ON Waybills
FOR EACH ROW
BEGIN
    SIGNAL SQLSTATE '45000'
    SET MESSAGE_TEXT = 'BR-09 Violation: Legal shipping waybills cannot be deleted. Record a RETURN movement instead.';
END //
DELIMITER ;

-- ============================================================================
-- STORED PROCEDURE: BR-05 (Boşluksuz Ardışık İrsaliye Numarası Üretimi)
-- ============================================================================
DELIMITER //
CREATE PROCEDURE usp_issue_waybill(
    IN p_order_id INT,
    IN p_carrier_vkn VARCHAR(10),
    IN p_plate_number VARCHAR(15)
)
BEGIN
    DECLARE v_next_seq INT;
    DECLARE v_waybill_no VARCHAR(30);

    START TRANSACTION;
    
    -- Mevcut en büyük irsaliye ID'sini satır kilidiyle (FOR UPDATE) oku
    SELECT COALESCE(MAX(waybill_id), 0) + 1 INTO v_next_seq
    FROM Waybills FOR UPDATE;

    SET v_waybill_no = CONCAT('IRS-2026-', LPAD(v_next_seq, 6, '0'));

    INSERT INTO Waybills (order_id, waybill_no, carrier_vkn, plate_number)
    VALUES (p_order_id, v_waybill_no, p_carrier_vkn, p_plate_number);

    UPDATE Orders SET status = 'Issued' WHERE order_id = p_order_id;

    COMMIT;
END //
DELIMITER ;