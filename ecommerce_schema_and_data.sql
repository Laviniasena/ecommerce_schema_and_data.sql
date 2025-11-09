-- ecommerce_schema_and_data.sql
-- Schema and sample data for the E-commerce logical model challenge
-- Generated: 2025-11-09T20:22:43.092239

-- Drop tables if exist (for rerun convenience)
DROP TABLE IF EXISTS order_items CASCADE;
DROP TABLE IF EXISTS deliveries CASCADE;
DROP TABLE IF EXISTS payments CASCADE;
DROP TABLE IF EXISTS orders CASCADE;
DROP TABLE IF EXISTS addresses CASCADE;
DROP TABLE IF EXISTS clients CASCADE;
DROP TABLE IF EXISTS sellers CASCADE;
DROP TABLE IF EXISTS suppliers CASCADE;
DROP TABLE IF EXISTS products CASCADE;
DROP TABLE IF EXISTS product_supplier CASCADE;
DROP TABLE IF EXISTS inventories CASCADE;
DROP TABLE IF EXISTS payment_methods CASCADE;

-- Clients: can be PF (pessoa física) or PJ (pessoa jurídica), mutually exclusive constraint
CREATE TABLE clients (
    client_id SERIAL PRIMARY KEY,
    cliente_tipo CHAR(2) NOT NULL CHECK (cliente_tipo IN ('PF','PJ')),
    nome VARCHAR(200) NOT NULL,
    cpf VARCHAR(14),          -- for PF (format '000.000.000-00')
    cnpj VARCHAR(18),         -- for PJ (format '00.000.000/0000-00')
    email VARCHAR(200) UNIQUE,
    telefone VARCHAR(30),
    created_at TIMESTAMP DEFAULT now(),
    CHECK (
        -- either cpf is set for PF and cnpj is null, or cnpj set for PJ and cpf is null
        (cliente_tipo = 'PF' AND cpf IS NOT NULL AND cnpj IS NULL)
        OR
        (cliente_tipo = 'PJ' AND cnpj IS NOT NULL AND cpf IS NULL)
    )
);

-- Addresses (multiple addresses possible)
CREATE TABLE addresses (
    address_id SERIAL PRIMARY KEY,
    client_id INTEGER NOT NULL REFERENCES clients(client_id) ON DELETE CASCADE,
    rua VARCHAR(255) NOT NULL,
    cidade VARCHAR(100),
    estado VARCHAR(100),
    cep VARCHAR(20),
    complemento VARCHAR(200),
    tipo VARCHAR(50) -- ex: 'Entrega', 'Cobrança'
);

-- Payment methods (catalog)
CREATE TABLE payment_methods (
    payment_method_id SERIAL PRIMARY KEY,
    metodo_nome VARCHAR(100) NOT NULL -- ex: 'Cartão de Crédito', 'Boleto', 'PayPal'
);

-- Clients can register multiple payment methods (many-to-many with additional data)
CREATE TABLE payments (
    payment_id SERIAL PRIMARY KEY,
    client_id INTEGER NOT NULL REFERENCES clients(client_id) ON DELETE CASCADE,
    payment_method_id INTEGER NOT NULL REFERENCES payment_methods(payment_method_id),
    dados VARCHAR(300), -- token / masked card / instruction
    default_flag BOOLEAN DEFAULT FALSE,
    created_at TIMESTAMP DEFAULT now()
);

-- Suppliers
CREATE TABLE suppliers (
    supplier_id SERIAL PRIMARY KEY,
    nome VARCHAR(200) NOT NULL,
    contato VARCHAR(200)
);

-- Sellers (vendedores); e.g., employee or marketplace seller.
-- A seller may also be a supplier (the same person/company) -> represented by nullable supplier_id FK
CREATE TABLE sellers (
    seller_id SERIAL PRIMARY KEY,
    nome VARCHAR(200) NOT NULL,
    contato VARCHAR(200),
    supplier_id INTEGER REFERENCES suppliers(supplier_id) -- optional link
);

-- Products
CREATE TABLE products (
    product_id SERIAL PRIMARY KEY,
    sku VARCHAR(50) UNIQUE,
    nome VARCHAR(200) NOT NULL,
    descricao TEXT,
    preco_unitario NUMERIC(10,2) NOT NULL CHECK (preco_unitario >= 0),
    digital BOOLEAN DEFAULT TRUE -- digital or physical
);

-- Product-Supplier many-to-many (a product may have multiple suppliers)
CREATE TABLE product_supplier (
    product_id INTEGER REFERENCES products(product_id) ON DELETE CASCADE,
    supplier_id INTEGER REFERENCES suppliers(supplier_id) ON DELETE CASCADE,
    fornecedor_sku VARCHAR(100),
    PRIMARY KEY (product_id, supplier_id)
);

-- Inventories (for products managed by suppliers/stocks). For digital may be null.
CREATE TABLE inventories (
    inventory_id SERIAL PRIMARY KEY,
    product_id INTEGER REFERENCES products(product_id) ON DELETE CASCADE,
    supplier_id INTEGER REFERENCES suppliers(supplier_id),
    quantidade INTEGER NOT NULL DEFAULT 0,
    ultimo_ajuste TIMESTAMP DEFAULT now()
);

-- Orders
CREATE TABLE orders (
    order_id SERIAL PRIMARY KEY,
    client_id INTEGER NOT NULL REFERENCES clients(client_id),
    seller_id INTEGER REFERENCES sellers(seller_id),
    endereco_entrega_id INTEGER REFERENCES addresses(address_id),
    total NUMERIC(12,2) NOT NULL DEFAULT 0 CHECK (total >= 0),
    status VARCHAR(50) DEFAULT 'Pendente',
    created_at TIMESTAMP DEFAULT now()
);

-- Order items (line items)
CREATE TABLE order_items (
    order_item_id SERIAL PRIMARY KEY,
    order_id INTEGER NOT NULL REFERENCES orders(order_id) ON DELETE CASCADE,
    product_id INTEGER NOT NULL REFERENCES products(product_id),
    quantidade INTEGER NOT NULL CHECK (quantidade > 0),
    preco_unitario NUMERIC(10,2) NOT NULL CHECK (preco_unitario >= 0),
    subtotal NUMERIC(12,2) GENERATED ALWAYS AS (quantidade * preco_unitario) STORED
);

-- Deliveries (each order may have one delivery with status and tracking code)
CREATE TABLE deliveries (
    delivery_id SERIAL PRIMARY KEY,
    order_id INTEGER UNIQUE REFERENCES orders(order_id) ON DELETE CASCADE, -- one-to-one
    status VARCHAR(50) NOT NULL DEFAULT 'Aguardando',
    codigo_rastreamento VARCHAR(100),
    atualizado_em TIMESTAMP DEFAULT now()
);

-- Example queries to insert reference data and sample rows will follow below.
-- Insert payment methods
INSERT INTO payment_methods (metodo_nome) VALUES
('Cartão de Crédito'), ('Boleto'), ('PayPal'), ('Pix');

-- Insert sample suppliers
INSERT INTO suppliers (nome, contato) VALUES
('Alpha Games Ltda', 'alpha@fornecedor.com'), 
('Beta Studios', 'contato@beta.com'),
('Cloud Services SA', 'cloud@services.com');

-- Insert sellers (note one seller linked to supplier to demonstrate "seller also supplier")
INSERT INTO sellers (nome, contato, supplier_id) VALUES
('Carlos Vendas','carlos@vendas.com', NULL),
('Beta Market','beta@market.com', 2); -- seller that is also supplier (supplier_id = 2)

-- Insert some products
INSERT INTO products (sku, nome, descricao, preco_unitario, digital) VALUES
('G-NQ-001','Game: Nova Quest','RPG indie',29.90, TRUE),
('G-PR-002','Game: PixelRace','Corrida pixelada',19.90, TRUE),
('S-PC-003','Subscription: ProCloud','Assinatura mensal ProCloud',9.90, TRUE),
('SW-SF-004','Software: StudioFX','Editor de mídia',49.90, TRUE),
('DLC-DS-005','DLC: DarkSkins','Pacote de skins',4.90, TRUE),
('BND-IP-006','Bundle: IndiePack','Pacote de jogos',14.90, TRUE),
('SV-CS-007','Service: CloudSave','Serviço de backup',3.90, TRUE);

-- Link products to suppliers
INSERT INTO product_supplier (product_id, supplier_id, fornecedor_sku)
SELECT p.product_id, s.supplier_id, CONCAT('F-', p.product_id, '-', s.supplier_id)
FROM products p CROSS JOIN suppliers s
WHERE p.nome LIKE 'Game:%' OR p.nome LIKE 'Software:%' OR p.nome LIKE 'Subscription:%';

-- Create some clients (PF and PJ)
INSERT INTO clients (cliente_tipo, nome, cpf, email, telefone) VALUES
('PF', 'Mariana Silva', '123.456.789-10', 'mariana@example.com', '81999990000'),
('PF', 'Hugo Costa', '987.654.321-00', 'hugo@example.com', '81988880000'),
('PJ', 'Empresa XPTO Ltda', NULL, 'contato@xpto.com', '1133333000'),
('PJ', 'Agencia Digital SA', NULL, 'contato@agencia.com', '1199999000');

-- For PJ clients we should set cnpj (update)
UPDATE clients SET cnpj = '12.345.678/0001-90' WHERE nome = 'Empresa XPTO Ltda';
UPDATE clients SET cnpj = '98.765.432/0001-10' WHERE nome = 'Agencia Digital SA';

-- Add addresses
INSERT INTO addresses (client_id, rua, cidade, estado, cep, tipo) VALUES
(1, 'Rua A, 100', 'Recife', 'PE', '50000-000', 'Entrega'),
(2, 'Av B, 200', 'Recife', 'PE', '50000-001', 'Entrega'),
(3, 'Rua C, 300', 'São Paulo', 'SP', '01000-000', 'Entrega');

-- Add payment registrations for clients (multiple methods allowed)
INSERT INTO payments (client_id, payment_method_id, dados, default_flag) VALUES
(1, 1, 'cartao_****1111', TRUE),
(1, 4, 'pix:mariana@pix', FALSE),
(3, 2, 'boleto_ref_0001', TRUE);

-- Create orders and items
INSERT INTO orders (client_id, seller_id, endereco_entrega_id, total, status) VALUES
(1, 1, 1, 0, 'Pendente'),
(2, 2, 2, 0, 'Enviado'),
(3, 2, 3, 0, 'Entregue');

-- Insert order items (calculations via generated column)
INSERT INTO order_items (order_id, product_id, quantidade, preco_unitario) VALUES
(1, 1, 1, 29.90),
(1, 3, 2, 9.90),
(2, 2, 1, 19.90),
(2, 5, 3, 4.90),
(3, 4, 1, 49.90),
(3, 6, 1, 14.90);

-- Update orders total using aggregation
UPDATE orders SET total = oi.sum_total
FROM (
    SELECT order_id, SUM(subtotal) AS sum_total
    FROM order_items GROUP BY order_id
) AS oi WHERE orders.order_id = oi.order_id;

-- Create deliveries with status and tracking number
INSERT INTO deliveries (order_id, status, codigo_rastreamento) VALUES
(1, 'Aguardando', NULL),
(2, 'Em Trânsito', 'TRK123456789'),
(3, 'Entregue', 'TRK987654321');

-- Create inventory entries (some products managed by suppliers)
INSERT INTO inventories (product_id, supplier_id, quantidade) VALUES
(1, 1, 50),
(2, 2, 30),
(4, 2, 10),
(5, 1, 200);

-- ------------------------
-- Example complex queries
-- ------------------------

-- 1) Recuperações simples com SELECT: listar produtos
SELECT product_id, sku, nome, preco_unitario FROM products ORDER BY nome;

-- 2) Filtros com WHERE: produtos com preco > 20
SELECT product_id, nome, preco_unitario FROM products WHERE preco_unitario > 20 ORDER BY preco_unitario DESC;

-- 3) Atributo derivado: total gasto por cliente (uso de expressão)
-- Pergunta: Quanto cada cliente gastou (soma de orders.total)?
SELECT c.client_id, c.nome, COALESCE(SUM(o.total),0) AS total_gasto
FROM clients c
LEFT JOIN orders o ON o.client_id = c.client_id
GROUP BY c.client_id, c.nome
ORDER BY total_gasto DESC;

-- 4) HAVING: clientes que gastaram mais de R$50
SELECT c.client_id, c.nome, SUM(o.total) AS total_gasto
FROM clients c JOIN orders o ON o.client_id = c.client_id
GROUP BY c.client_id, c.nome
HAVING SUM(o.total) > 50;

-- 5) Junções entre tabelas: listar pedidos com itens, cliente e entrega
SELECT o.order_id, c.nome AS cliente, o.total, d.status AS entrega_status, d.codigo_rastreamento
FROM orders o
JOIN clients c ON c.client_id = o.client_id
LEFT JOIN deliveries d ON d.order_id = o.order_id
ORDER BY o.created_at DESC;

-- 6) Pergunta: Quantos pedidos foram feitos por cada cliente?
SELECT c.client_id, c.nome, COUNT(o.order_id) AS pedidos_count
FROM clients c LEFT JOIN orders o ON o.client_id = o.client_id
GROUP BY c.client_id, c.nome
ORDER BY pedidos_count DESC;

-- 7) Pergunta: Algum vendedor também é fornecedor?
-- Resposta: buscar sellers que têm supplier_id not null (linked)
SELECT s.seller_id, s.nome AS seller_nome, sup.nome AS supplier_nome
FROM sellers s LEFT JOIN suppliers sup ON s.supplier_id = sup.supplier_id
WHERE s.supplier_id IS NOT NULL;

-- 8) Relação de produtos, fornecedores e estoques
SELECT p.product_id, p.nome AS produto, sup.supplier_id, sup.nome AS fornecedor, inv.quantidade AS estoque
FROM products p
LEFT JOIN product_supplier ps ON ps.product_id = p.product_id
LEFT JOIN suppliers sup ON sup.supplier_id = ps.supplier_id
LEFT JOIN inventories inv ON inv.product_id = p.product_id AND inv.supplier_id = sup.supplier_id
ORDER BY p.nome;

-- 9) Relação de nomes dos fornecedores e nomes dos produtos
SELECT sup.nome AS fornecedor, p.nome AS produto
FROM suppliers sup
JOIN product_supplier ps ON ps.supplier_id = sup.supplier_id
JOIN products p ON p.product_id = ps.product_id
ORDER BY sup.nome, p.nome;

-- 10) Query com expressão derivada e filtros complexos
-- Pergunta: Quais clientes PF gastaram mais que R$20 nos últimos 30 dias?
SELECT c.client_id, c.nome, SUM(o.total) AS total_30d
FROM clients c
JOIN orders o ON o.client_id = c.client_id
WHERE c.cliente_tipo = 'PF' AND o.created_at >= now() - INTERVAL '30 days'
GROUP BY c.client_id, c.nome
HAVING SUM(o.total) > 20
ORDER BY total_30d DESC;

-- 11) Exemplo de junção com múltiplas tabelas para relatório de vendas por mês e canal
SELECT to_char(o.created_at, 'YYYY-MM') AS mes, pm.metodo_nome AS metodo_pagto, COUNT(DISTINCT o.order_id) AS pedidos, SUM(o.total) AS receita_total
FROM orders o
LEFT JOIN payments pay ON pay.client_id = o.client_id
LEFT JOIN payment_methods pm ON pm.payment_method_id = pay.payment_method_id
GROUP BY mes, pm.metodo_nome
ORDER BY mes DESC, receita_total DESC;

-- End of file
