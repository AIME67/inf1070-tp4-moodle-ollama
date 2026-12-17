-- Creer utisateur 'moodle' qui peut acceder a partir du reseau lmsnet
CREATE USER 'moodle'@'10.91.0.0/29' IDENTIFIED BY 'INF1070moodle';
-- Creer base de donnees 'moodle'
CREATE DATABASE moodle CHARACTER SET utf8mb4 COLLATE utf8mb4_unicode_ci;
-- attribuer toutes les permission a la base de donnees
GRANT ALL PRIVILEGES ON moodle.* TO 'moodle'@'10.91.0.0/29';
-- Assigner un mot de passe a 'root' de mysql. Pas confondre avec root Linux
ALTER USER 'root'@'localhost' IDENTIFIED BY 'INF1070pass';
flush privileges;
exit;