-- OPTIONAL. After promoting your first verified attendant, import once.
-- Uses the category and station IDs in a fresh lablink.sql installation.
SET @manager = (SELECT MIN(id) FROM users WHERE role='attendant');
START TRANSACTION;
INSERT INTO equipment(owner,category,lab,name,specs,stock)
SELECT @manager,category,lab,name,specs,stock FROM (
 SELECT 1 category,1 lab,'Digital oscilloscope' name,'Two channels, 100 MHz, two probes' specs,2 stock
 UNION ALL SELECT 1,1,'Soldering station','Temperature control, stand and cleaning sponge',3
 UNION ALL SELECT 2,2,'Robotics kit','Controller, ultrasonic sensor and motors',2
 UNION ALL SELECT 3,3,'3D printer','FDM, PLA, 220 mm build plate',1
 UNION ALL SELECT 4,4,'Mirrorless camera','24 MP body, zoom lens and battery',2
 UNION ALL SELECT 4,4,'VR headset','Headset, two controllers and charging cable',2
) samples WHERE @manager IS NOT NULL AND NOT EXISTS (SELECT 1 FROM equipment);
INSERT INTO windows_open(item,start_at,end_at)
 SELECT id,UNIX_TIMESTAMP()-60,UNIX_TIMESTAMP()+2592000 FROM equipment
 WHERE owner=@manager AND NOT EXISTS(SELECT 1 FROM windows_open);
COMMIT;
