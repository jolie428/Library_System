<?php
require __DIR__ . '/db_connection.php';

$tables = $pdo->query('SHOW TABLES')->fetchAll(PDO::FETCH_COLUMN);
echo 'Connected. Tables: ' . count($tables);
