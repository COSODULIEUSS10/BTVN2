
-- 1.1. Khởi tạo cấu trúc bảng Patients
DROP TABLE IF EXISTS Patients;
CREATE TABLE Patients (
    Patient_ID INT AUTO_INCREMENT PRIMARY KEY,
    Full_Name VARCHAR(100),
    Phone VARCHAR(20),
    Age INT,
    Address VARCHAR(255)
);

-- 1.2. Tạo Procedure để nạp dữ liệu mẫu (Seeding Data)
DELIMITER //
CREATE PROCEDURE SeedPatients()
BEGIN
    DECLARE i INT DEFAULT 1;
    -- Tắt kiểm tra khóa ngoại và autocommit để tăng tốc độ nạp dữ liệu ban đầu
    SET autocommit = 0;
    WHILE i <= 500000 DO
        INSERT INTO Patients (Full_Name, Phone, Age, Address)
        VALUES (
            CONCAT('Patient ', i), 
            CONCAT('090', i), 
            FLOOR(RAND()*100), 
            'Ho Chi Minh City'
        );
        -- Commit theo lô (batch) để tránh tràn bộ nhớ
        IF i % 10000 = 0 THEN
            COMMIT;
        END IF;
        SET i = i + 1;
    END WHILE;
    COMMIT;
    SET autocommit = 1;
END //
DELIMITER ;

-- 1.3. Thực thi nạp dữ liệu (Lưu ý: Quá trình này có thể mất vài phút)
CALL SeedPatients();

-- 2.1. TRƯỚC KHI ĐÁNH INDEX
-- Thực hiện tìm kiếm bệnh nhân theo số điện thoại
SELECT * FROM Patients WHERE Phone = '090250000'; 
-- Ghi chú: Thời gian thực thi thường rơi vào khoảng > 0.3s - 1s tùy cấu hình máy.

-- Sử dụng EXPLAIN để phân tích
EXPLAIN SELECT * FROM Patients WHERE Phone = '090250000';
/* KẾT QUẢ PHÂN TÍCH (Non-Indexed):
   - type: ALL (Full Table Scan) -> Database phải quét qua toàn bộ 500.000 dòng.
   - rows: 500.000 (Rất tệ cho hiệu năng).
*/

-- 2.2. TIẾN HÀNH ĐÁNH INDEX TRÊN CỘT PHONE
CREATE INDEX idx_phone ON Patients(Phone);

-- 2.3. SAU KHI ĐÁNH INDEX
SELECT * FROM Patients WHERE Phone = '090250000';
-- Ghi chú: Thời gian thực thi gần như ngay lập tức (~ 0.001s).

EXPLAIN SELECT * FROM Patients WHERE Phone = '090250000';
/* KẾT QUẢ PHÂN TÍCH (Indexed):
   - type: ref (Index Lookup) -> Database tìm trực tiếp qua cây chỉ mục B-Tree.
   - rows: 1 (Cực kỳ tối ưu).
*/

/* THỰC NGHIỆM: So sánh thời gian chèn 1.000 dòng mới.
   1. Khi không có Index idx_phone: Database chỉ việc ghi dữ liệu vào cuối bảng.
   2. Khi có Index idx_phone: Database vừa phải ghi dữ liệu, vừa phải cập nhật lại 
      vị trí của số điện thoại đó trong cây B-Tree của Index.
*/

-- Script đo lường giả lập (thực hiện lặp lại nhiều lần để thấy sự chênh lệch)
-- INSERT INTO Patients (Full_Name, Phone, Age, Address) VALUES ('New Patient', '0999999', 30, 'Hanoi');


/*
   NHẬN XÉT VỀ SỰ "ĐÁNH ĐỔI" TÀI NGUYÊN:

   1. Ưu điểm (Tốc độ Đọc - SELECT):
      - Index giúp chuyển đổi từ "Quét toàn bảng" (Full Table Scan) sang "Tìm kiếm chỉ mục" (Index Seek).
      - Hiệu quả tăng lên hàng trăm, thậm chí hàng ngàn lần khi dữ liệu lên tới hàng triệu dòng.
      - Giảm tải cực lớn cho CPU của máy chủ Database.

   2. Nhược điểm (Tốc độ Ghi - INSERT/UPDATE/DELETE):
      - Làm chậm tốc độ ghi dữ liệu. Mỗi khi thêm/sửa/xóa, hệ thống phải mất thêm công sức 
        để "sắp xếp" lại mục lục (Index).
      - Tốn thêm không gian lưu trữ (Disk Space) để chứa cây chỉ mục.

   3. Kết luận thực tế:
      - Trong bài toán Tiếp nhận bệnh nhân: Việc đánh Index cho cột Phone là CẦN THIẾT. 
      - Lý do: Tần suất bộ phận Tiếp tân tra cứu thông tin (SELECT) nhiều hơn rất nhiều 
        so với việc thêm bệnh nhân mới (INSERT). 
      - Chúng ta chấp nhận việc INSERT chậm đi vài mili giây để đổi lấy việc khách hàng 
        không phải chờ đợi hàng phút khi tra cứu.
*/
