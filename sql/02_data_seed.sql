-- ============================================================================
-- SOHA PARTS: SEED DATA SCRIPT (02_data_seed.sql) - 85+ Coherent Rows
-- ============================================================================
USE soha_parts;

-- 1. VEHICLES (8 Araç - ISO 3779 Uyumlu 17 Haneli VIN)
INSERT INTO Vehicles (vin, make, model, year, engine_code) VALUES
('WVWZZZ1KZ8W123456', 'Volkswagen', 'Golf 7', 2018, 'CKFC 2.0 TDI'),
('WVWZZZ3CZ9E234567', 'Volkswagen', 'Passat B8', 2019, 'CRBC 2.0 TDI'),
('WF0XXXGCDX8A34567', 'Ford', 'Focus Mk4', 2020, 'XWDA 1.5 EcoBlue'),
('VF1RFB00159456789', 'Renault', 'Megane IV', 2021, 'K9K 1.5 dCi'),
('WBA8E9G50GNU56789', 'BMW', '320d F30', 2017, 'B47D20 2.0d'),
('WDD2050041R678901', 'Mercedes-Benz', 'C200d W205', 2019, 'OM654 1.6d'),
('NMTBB3JE50R789012', 'Toyota', 'Corolla', 2022, '1ZR-FE 1.6'),
('TMBJG7NE0J0890123', 'Skoda', 'Octavia A7', 2018, 'CKFC 2.0 TDI');

-- 2. PARTS (12 Ana Yedek Parça)
INSERT INTO Parts (part_number, part_name, category, unit_price) VALUES
('SP-BRK-001', 'Ön Fren Diski Takımı (312mm)', 'Fren Sistemi', 3450.00),
('SP-BRK-002', 'Arka Fren Balata Takımı', 'Fren Sistemi', 1280.00),
('SP-FLT-003', 'Tam Sentetik Yağ Filtresi', 'Filtre Grubu', 420.00),
('SP-FLT-004', 'Aktif Karbonlu Polen Filtresi', 'Filtre Grubu', 510.00),
('SP-FLT-005', 'Yüksek Akışlı Hava Filtresi', 'Filtre Grubu', 640.00),
('SP-ENG-006', 'Devirdaim Su Pompası (Sensörlü)', 'Motor & Soğutma', 4850.00),
('SP-ENG-007', 'Triger Kayış & Gergi Seti', 'Motor & Soğutma', 6200.00),
('SP-SUS-008', 'Ön Amortisör (Gazlı - Sağ/Sol)', 'Süspansiyon', 3900.00),
('SP-SUS-009', 'Ön Salıncak Burcu Takımı', 'Süspansiyon', 1150.00),
('SP-ELK-010', 'Kızdırma Bujisi (4 Adet Set)', 'Ateşleme & Elektrik', 2100.00),
('SP-TRN-011', 'Çift Kütleli Volant & Debriyaj Seti', 'Aktarma Organları', 18500.00),
('SP-BDY-012', 'Ön Tampon Izgara & Sis Çerçevesi', 'Kaporta & Dış Aksam', 2750.00);

-- 3. CUSTOMERS (8 B2B Kurumsal Tamirhane / Filo Müşterisi)
INSERT INTO Customers (company_name, tax_number, contact_email, phone) VALUES
('Marmara Oto Servis A.Ş.', '1234567890', 'satinalma@marmaraoto.com.tr', '02125550101'),
('Büyükçekmece Bosch Car Service', '2345678901', 'yedekparca@bcekmecebcs.com', '02125550202'),
('Anadolu Filo Bakım Merkezi', '3456789012', 'depo@anadolufilo.com.tr', '02165550303'),
('Trakya VAG Grup Özel Servis', '4567890123', 'siparis@trakyavag.com', '02825550404'),
('Ege Dizel Pompa & Enjektör', '5678901234', 'info@egedizel.com.tr', '02325550505'),
('Başkent Premium Otomotiv', '6789012345', 'parca@baskentpremium.com', '03125550606'),
('İkitelli Ağır Vasıta & Ticari', '7890123456', 'lojistik@ikitelliticari.com', '02125550707'),
('Kadıköy Hızlı Bakım İstasyonu', '8901234567', 'tedarik@kadikoybakim.com', '02165550808');

-- 4. OEM_CROSS_REFERENCES (16 OEM / Muadil Eşleştirmesi - BR-01: Her parçaya >=1 OEM)
INSERT INTO OEM_Cross_References (part_id, oem_number, brand_name) VALUES
(1, '1K0615301AA', 'VW Original'),
(1, '0986479098', 'Bosch'),
(2, '3C0698451F', 'VW Original'),
(2, 'GDB1763', 'TRW'),
(3, '03N115562B', 'VW Original'),
(3, 'HU7020z', 'Mann-Filter'),
(4, '5Q0819653', 'VW Original'),
(5, '165464BA1A', 'Renault Original'),
(6, '04L121011E', 'VW Original'),
(6, 'PA1282', 'Graf'),
(7, '04L198119A', 'INA / Schaeffler'),
(8, '31316854691', 'BMW Original'),
(9, '5Q0407183E', 'Lemförder'),
(10, '03L963319A', 'Beru'),
(11, '415074009', 'LuK'),
(12, '5G0853677C', 'VW Original');

-- 5. VEHICLE_PART_COMPATIBILITY (15 Araç-Parça Uyumluluk Kaydı)
INSERT INTO Vehicle_Part_Compatibility (vehicle_id, part_id) VALUES
(1, 1), (1, 2), (1, 3), (1, 4), (1, 6), (1, 7), (1, 12),
(2, 1), (2, 3), (2, 6), (2, 11),
(8, 1), (8, 3), (8, 6),
(5, 8);

-- 6. INVENTORIES (12 Depo ve Raf Stok Kaydı - BR-06)
INSERT INTO Inventories (part_id, warehouse_code, shelf_location, quantity) VALUES
(1, 'IST-ANA', 'A-01-01', 24),
(2, 'IST-ANA', 'A-01-02', 40),
(3, 'IST-ANA', 'B-03-10', 110),
(4, 'IST-ANA', 'B-03-11', 85),
(5, 'IST-ANA', 'B-03-12', 65),
(6, 'IST-ANA', 'C-02-04', 1),  -- Kritik stok (Race Condition testi için 1 adet!)
(7, 'IST-ANA', 'C-02-05', 14),
(8, 'IST-ANA', 'D-04-01', 18),
(9, 'IST-ANA', 'D-04-02', 32),
(10, 'IST-ANA', 'E-01-08', 50),
(11, 'IST-ANA', 'F-05-01', 6),
(12, 'IST-ANA', 'G-01-03', 9);

-- 7. ORDERS (6 Satın Alma Siparişi)
INSERT INTO Orders (customer_id, order_number, order_date, status) VALUES
(1, 'ORD-2026-1001', '2026-12-01 10:15:00', 'Invoiced'),
(2, 'ORD-2026-1002', '2026-12-03 14:20:00', 'Issued'),
(4, 'ORD-2026-1003', '2026-12-05 09:45:00', 'Issued'),
(3, 'ORD-2026-1004', '2026-12-08 16:10:00', 'Reserved'),
(5, 'ORD-2026-1005', '2026-12-10 11:30:00', 'Draft'),
(6, 'ORD-2026-1006', '2026-12-11 15:00:00', 'Cancelled');

-- 8. WAYBILLS (3 Resmi Sevk İrsaliyesi - BR-04, BR-05, BR-07: Sadece carrier_vkn)
INSERT INTO Waybills (order_id, waybill_no, issue_date, carrier_vkn, plate_number) VALUES
(1, 'IRS-2026-000001', '2026-12-01 11:00:00', '9876543210', '34 AB 1234'),
(2, 'IRS-2026-000002', '2026-12-03 15:10:00', '8765432109', '34 CD 5678'),
(3, 'IRS-2026-000003', '2026-12-05 10:30:00', '7654321098', '59 EF 9012');

-- 9. WAYBILL_ITEMS (7 İrsaliye Kalemi - BR-08: Dinamik hesaplama için)
INSERT INTO Waybill_Items (waybill_id, part_id, shipped_quantity, unit_price, vat_rate) VALUES
(1, 1, 2, 3450.00, 0.20),
(1, 3, 4, 420.00, 0.20),
(2, 6, 1, 4850.00, 0.20),
(2, 7, 1, 6200.00, 0.20),
(3, 11, 1, 18500.00, 0.20),
(3, 2, 3, 1280.00, 0.20),
(3, 4, 5, 510.00, 0.20);

-- 10. STOCK_RESERVATIONS (3 Geçici Sepet Kilidi - BR-03)
INSERT INTO Stock_Reservations (inventory_id, customer_id, reserved_qty, reserved_at, expires_at, status) VALUES
(1, 1, 2, '2026-12-01 10:05:00', '2026-12-01 10:20:00', 'CONSUMED'),
(6, 2, 1, '2026-12-03 14:10:00', '2026-12-03 14:25:00', 'CONSUMED'),
(7, 3, 2, NOW(), DATE_ADD(NOW(), INTERVAL 15 MINUTE), 'ACTIVE');

-- 11. STOCK_MOVEMENTS (6 Denetim ve İade Hareket Kaydı - BR-09, BR-10)
INSERT INTO Stock_Movements (inventory_id, waybill_id, movement_type, quantity_delta, reason_code) VALUES
(1, 1, 'OUT', -2, 'DISPATCH_IRS_001'),
(3, 1, 'OUT', -4, 'DISPATCH_IRS_001'),
(6, 2, 'OUT', -1, 'DISPATCH_IRS_002'),
(11, 3, 'OUT', -1, 'DISPATCH_IRS_003'),
(3, NULL, 'IN', 50, 'SUPPLIER_RESTOCK_2026'),
(2, 1, 'RETURN', 1, 'CUSTOMER_FITMENT_RETURN');