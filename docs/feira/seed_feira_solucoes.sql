-- =====================================================================================
-- FUSEx Integra — dados de demonstração para a Feira de Soluções (03/12/2026)
--
-- O que este script faz (tudo numa transação: se algo falhar, nada é gravado):
--   1. Confere se os logins e cadastros de pessoas esperados existem.
--   2. Apaga pré-guias, guias, atendimentos, sessões, espelhos, faturas, histórico,
--      procedimentos e contratos.
--   3. NÃO altera nem apaga: usuario, beneficiario, medico, chefe_fusex, analista,
--      auditor, funocs (logins e perfis).
--   4. Renomeia as 3 OCS existentes, cria a Clínica 4 (com um login novo de recepção)
--      e remove OCS que não têm login vinculado (ex.: "OCS de teste da lisura").
--   5. Cadastra 12 procedimentos (3 por OCS) com contrato e gera os dados da feira.
--   6. No fim, lista os códigos de QR para copiar e colar na tela de baixa.
--
-- Senha de todos os logins continua a mesma (fusex123 nos logins padrão).
-- =====================================================================================

BEGIN;

-- 1. Conferência --------------------------------------------------------------------
DO $$
DECLARE
faltando TEXT := '';
    l TEXT;
BEGIN
    FOREACH l IN ARRAY ARRAY['52601815906','08301661305','73140628544','18609139034','99603082430',
                             '99351819019','62819482112','45091836233','28675310471'] LOOP
        IF NOT EXISTS (SELECT 1 FROM usuario WHERE login = l) THEN
            faltando := faltando || ' login ' || l;
END IF;
END LOOP;
    IF NOT EXISTS (SELECT 1 FROM medico WHERE benef_id = '222222222-00') THEN faltando := faltando || ' medico Carlos'; END IF;
    IF NOT EXISTS (SELECT 1 FROM medico WHERE benef_id = '333333333-00') THEN faltando := faltando || ' medico Ana'; END IF;
    IF NOT EXISTS (SELECT 1 FROM chefe_fusex WHERE benef_id = '444444444-00') THEN faltando := faltando || ' chefe Roberto'; END IF;
    IF NOT EXISTS (SELECT 1 FROM analista WHERE benef_id = '555555555-00') THEN faltando := faltando || ' emissor Mariana'; END IF;
    IF NOT EXISTS (SELECT 1 FROM auditor WHERE benef_id = '666666666-00') THEN faltando := faltando || ' auditor Paulo'; END IF;
    IF NOT EXISTS (SELECT 1 FROM beneficiario WHERE preccp = '111111111-00') THEN faltando := faltando || ' beneficiario Beltrano'; END IF;
    FOREACH l IN ARRAY ARRAY['12345678000199','98765432000111','11222333000144'] LOOP
        IF NOT EXISTS (SELECT 1 FROM ocs WHERE cnpj = l) THEN
            faltando := faltando || ' OCS ' || l;
END IF;
END LOOP;
    IF faltando <> '' THEN
        RAISE EXCEPTION 'Banco diferente do esperado, nada foi alterado. Faltando:%', faltando;
END IF;
END $$;

-- 2. Limpeza (sem CASCADE: se alguma tabela de login dependesse destas, o comando falharia)
TRUNCATE TABLE historico_status, item_fatura, fatura, espelho_item, espelho, sessao_procedimento,
               guia_proc, pre_guia_proc, pre_guia, guia, guia_numeracao_anual, contrato, procedimento
    RESTART IDENTITY;

-- 3. OCS --------------------------------------------------------------------------------

UPDATE ocs SET nome = 'Clínica 1 - Cardiologia' WHERE cnpj = '12345678000199';
UPDATE ocs SET nome = 'Clínica 2 - Fisioterapia' WHERE cnpj = '98765432000111';
UPDATE ocs SET nome = 'Clínica 3 - Laboratório de Análises Clínicas' WHERE cnpj = '11222333000144';
INSERT INTO ocs (cnpj, nome) VALUES ('44555666000177', 'Clínica 4 - Diagnóstico por Imagem')
    ON CONFLICT (cnpj) DO UPDATE SET nome = EXCLUDED.nome;

-- OCS sem login (sobras de teste) saem da lista; as que têm login ficam.
DELETE FROM ocs o
WHERE o.cnpj NOT IN ('12345678000199', '98765432000111', '11222333000144', '44555666000177')
  AND NOT EXISTS (SELECT 1 FROM funocs f WHERE f.ocs_id = o.cnpj);

-- Login novo para a recepção da Clínica 4 (CPF 31415926590, senha fusex123). Nenhum login existente é alterado.
INSERT INTO usuario (login, senha)
VALUES ('31415926590', '$2a$10$nB/cKLQjqlQqZVheNQrkOO66i9qAzvN0nmY5.yYBFyt3t.aK/u/8a')
    ON CONFLICT (login) DO NOTHING;

INSERT INTO funocs (cargo, ocs_id, usuario_id)
SELECT 'Recepção', '44555666000177', u.id FROM usuario u
WHERE u.login = '31415926590'
  AND NOT EXISTS (SELECT 1 FROM funocs f WHERE f.usuario_id = u.id)
  AND NOT EXISTS (SELECT 1 FROM beneficiario b WHERE b.usuario_id = u.id);

-- Beneficiários extras, sem login, só para variar os nomes nas telas.
INSERT INTO beneficiario (preccp, dependente, grupo, data_nasc, nome, ug, cotista) VALUES
                                                                                       ('777777777-00', FALSE, 'Titular',    '1988-04-12', 'Juliana Ferreira', 'UG Caçapava', TRUE),
                                                                                       ('777777777-01', TRUE,  'Dependente', '2014-08-03', 'Lucas Ferreira',   'UG Caçapava', TRUE),
                                                                                       ('888888888-00', FALSE, 'Titular',    '1968-12-01', 'Marcos Pereira',   'UG Caçapava', TRUE),
                                                                                       ('999999999-00', FALSE, 'Titular',    '1993-06-25', 'Helena Rocha',     'UG Caçapava', TRUE)
    ON CONFLICT (preccp) DO NOTHING;

-- 4. Procedimentos e contratos (3 por OCS) ---------------------------------------------
INSERT INTO procedimento (id, nome) VALUES
                                        (1, 'Consulta cardiológica'),
                                        (2, 'Eletrocardiograma (ECG)'),
                                        (3, 'Ecocardiograma transtorácico'),
                                        (4, 'Sessão de fisioterapia motora'),
                                        (5, 'Sessão de RPG (reeducação postural global)'),
                                        (6, 'Sessão de fisioterapia respiratória'),
                                        (7, 'Hemograma completo'),
                                        (8, 'Glicemia de jejum'),
                                        (9, 'Perfil lipídico (colesterol e triglicerídeos)'),
                                        (10, 'Raio-X de tórax'),
                                        (11, 'Ultrassonografia de abdome total'),
                                        (12, 'Ressonância magnética de joelho');

INSERT INTO contrato (id, proc_id, ocs_id, valor) VALUES
                                                      (1, 1, '12345678000199', 250.00),
                                                      (2, 2, '12345678000199', 90.00),
                                                      (3, 3, '12345678000199', 380.00),
                                                      (4, 4, '98765432000111', 80.00),
                                                      (5, 5, '98765432000111', 110.00),
                                                      (6, 6, '98765432000111', 95.00),
                                                      (7, 7, '11222333000144', 35.00),
                                                      (8, 8, '11222333000144', 18.00),
                                                      (9, 9, '11222333000144', 60.00),
                                                      (10, 10, '44555666000177', 75.00),
                                                      (11, 11, '44555666000177', 180.00),
                                                      (12, 12, '44555666000177', 950.00);

-- 5. Guias emitidas (o número anual é gerado pelo trigger, em ordem de emissão) ---------
INSERT INTO guia (id, benf_id, med_id, emissor_id, chefe_id, status, data_emissao) VALUES
                                                                                       (1, '111111111-00', (SELECT id FROM medico WHERE benef_id = '333333333-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), NULL, 'EXPIRADA', '2026-09-20'),
                                                                                       (2, '999999999-00', (SELECT id FROM medico WHERE benef_id = '333333333-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), (SELECT id FROM chefe_fusex WHERE benef_id = '444444444-00'), 'FINALIZADA', '2026-10-02'),
                                                                                       (3, '123456789-00', (SELECT id FROM medico WHERE benef_id = '222222222-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), NULL, 'FINALIZADA', '2026-10-05'),
                                                                                       (4, '777777777-00', (SELECT id FROM medico WHERE benef_id = '333333333-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), NULL, 'FINALIZADA', '2026-10-06'),
                                                                                       (5, '888888888-00', (SELECT id FROM medico WHERE benef_id = '222222222-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), (SELECT id FROM chefe_fusex WHERE benef_id = '444444444-00'), 'FINALIZADA', '2026-10-07'),
                                                                                       (6, '123456789-00', (SELECT id FROM medico WHERE benef_id = '222222222-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), NULL, 'FINALIZADA', '2026-11-04'),
                                                                                       (7, '111111111-00', (SELECT id FROM medico WHERE benef_id = '222222222-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), (SELECT id FROM chefe_fusex WHERE benef_id = '444444444-00'), 'FINALIZADA', '2026-11-06'),
                                                                                       (8, '777777777-01', (SELECT id FROM medico WHERE benef_id = '333333333-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), NULL, 'FINALIZADA', '2026-11-10'),
                                                                                       (9, '999999999-00', (SELECT id FROM medico WHERE benef_id = '333333333-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), NULL, 'EMITIDA', '2026-11-15'),
                                                                                       (10, '123456789-00', (SELECT id FROM medico WHERE benef_id = '222222222-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), (SELECT id FROM chefe_fusex WHERE benef_id = '444444444-00'), 'EMITIDA', '2026-11-18'),
                                                                                       (11, '777777777-00', (SELECT id FROM medico WHERE benef_id = '222222222-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), NULL, 'EMITIDA', '2026-11-20'),
                                                                                       (12, '123456789-00', (SELECT id FROM medico WHERE benef_id = '333333333-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), NULL, 'EMITIDA', '2026-11-25'),
                                                                                       (13, '123456789-00', (SELECT id FROM medico WHERE benef_id = '222222222-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), NULL, 'EMITIDA', '2026-11-28'),
                                                                                       (14, '111111111-00', (SELECT id FROM medico WHERE benef_id = '222222222-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), (SELECT id FROM chefe_fusex WHERE benef_id = '444444444-00'), 'EMITIDA', '2026-11-30'),
                                                                                       (15, '888888888-00', (SELECT id FROM medico WHERE benef_id = '333333333-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), NULL, 'EMITIDA', '2026-12-01');

-- 6. Pré-guias (as emitidas apontam para a guia) -----------------------------------------
INSERT INTO pre_guia (id, status, chefe_id, data_reprovacao, motivo_reprovacao, benf_id, med_id, emissor_id,
                      data_criacao, data_aprovacao_medico, data_aprovacao_chefe, guia_id,
                      assinatura_usuario_id, assinatura_nome, assinatura_perfil, assinatura_data) VALUES
                                                                                                      (1, 'EMITIDA', NULL, NULL, NULL, '111111111-00', (SELECT id FROM medico WHERE benef_id = '333333333-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), '2026-09-18', '2026-09-19 14:00:00', NULL, 1, (SELECT id FROM usuario WHERE login = '73140628544'), 'Ana Souza', 'MEDICO', '2026-09-19 14:00:00'),
                                                                                                      (2, 'EMITIDA', (SELECT id FROM chefe_fusex WHERE benef_id = '444444444-00'), NULL, NULL, '999999999-00', (SELECT id FROM medico WHERE benef_id = '333333333-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), '2026-09-30', NULL, '2026-10-01 13:30:00', 2, (SELECT id FROM usuario WHERE login = '52601815906'), 'Roberto Lima', 'CHEFE', '2026-10-01 13:30:00'),
                                                                                                      (3, 'EMITIDA', NULL, NULL, NULL, '123456789-00', (SELECT id FROM medico WHERE benef_id = '222222222-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), '2026-10-03', '2026-10-04 18:00:00', NULL, 3, (SELECT id FROM usuario WHERE login = '08301661305'), 'Carlos Medeiros', 'MEDICO', '2026-10-04 18:00:00'),
                                                                                                      (4, 'EMITIDA', NULL, NULL, NULL, '777777777-00', (SELECT id FROM medico WHERE benef_id = '333333333-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), '2026-10-04', '2026-10-05 15:00:00', NULL, 4, (SELECT id FROM usuario WHERE login = '73140628544'), 'Ana Souza', 'MEDICO', '2026-10-05 15:00:00'),
                                                                                                      (5, 'EMITIDA', (SELECT id FROM chefe_fusex WHERE benef_id = '444444444-00'), NULL, NULL, '888888888-00', (SELECT id FROM medico WHERE benef_id = '222222222-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), '2026-10-05', NULL, '2026-10-06 19:30:00', 5, (SELECT id FROM usuario WHERE login = '52601815906'), 'Roberto Lima', 'CHEFE', '2026-10-06 19:30:00'),
                                                                                                      (6, 'EMITIDA', NULL, NULL, NULL, '123456789-00', (SELECT id FROM medico WHERE benef_id = '222222222-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), '2026-11-02', '2026-11-03 14:10:00', NULL, 6, (SELECT id FROM usuario WHERE login = '08301661305'), 'Carlos Medeiros', 'MEDICO', '2026-11-03 14:10:00'),
                                                                                                      (7, 'EMITIDA', (SELECT id FROM chefe_fusex WHERE benef_id = '444444444-00'), NULL, NULL, '111111111-00', (SELECT id FROM medico WHERE benef_id = '222222222-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), '2026-11-04', NULL, '2026-11-05 13:00:00', 7, (SELECT id FROM usuario WHERE login = '52601815906'), 'Roberto Lima', 'CHEFE', '2026-11-05 13:00:00'),
                                                                                                      (8, 'EMITIDA', NULL, NULL, NULL, '777777777-01', (SELECT id FROM medico WHERE benef_id = '333333333-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), '2026-11-08', '2026-11-09 17:45:00', NULL, 8, (SELECT id FROM usuario WHERE login = '73140628544'), 'Ana Souza', 'MEDICO', '2026-11-09 17:45:00'),
                                                                                                      (9, 'EMITIDA', NULL, NULL, NULL, '999999999-00', (SELECT id FROM medico WHERE benef_id = '333333333-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), '2026-11-13', '2026-11-14 12:40:00', NULL, 9, (SELECT id FROM usuario WHERE login = '73140628544'), 'Ana Souza', 'MEDICO', '2026-11-14 12:40:00'),
                                                                                                      (10, 'EMITIDA', (SELECT id FROM chefe_fusex WHERE benef_id = '444444444-00'), NULL, NULL, '123456789-00', (SELECT id FROM medico WHERE benef_id = '222222222-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), '2026-11-16', NULL, '2026-11-17 20:20:00', 10, (SELECT id FROM usuario WHERE login = '52601815906'), 'Roberto Lima', 'CHEFE', '2026-11-17 20:20:00'),
                                                                                                      (11, 'EMITIDA', NULL, NULL, NULL, '777777777-00', (SELECT id FROM medico WHERE benef_id = '222222222-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), '2026-11-18', '2026-11-19 14:00:00', NULL, 11, (SELECT id FROM usuario WHERE login = '08301661305'), 'Carlos Medeiros', 'MEDICO', '2026-11-19 14:00:00'),
                                                                                                      (12, 'EMITIDA', NULL, NULL, NULL, '123456789-00', (SELECT id FROM medico WHERE benef_id = '333333333-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), '2026-11-23', '2026-11-24 13:20:00', NULL, 12, (SELECT id FROM usuario WHERE login = '73140628544'), 'Ana Souza', 'MEDICO', '2026-11-24 13:20:00'),
                                                                                                      (13, 'EMITIDA', NULL, NULL, NULL, '123456789-00', (SELECT id FROM medico WHERE benef_id = '222222222-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), '2026-11-26', '2026-11-27 15:30:00', NULL, 13, (SELECT id FROM usuario WHERE login = '08301661305'), 'Carlos Medeiros', 'MEDICO', '2026-11-27 15:30:00'),
                                                                                                      (14, 'EMITIDA', (SELECT id FROM chefe_fusex WHERE benef_id = '444444444-00'), NULL, NULL, '111111111-00', (SELECT id FROM medico WHERE benef_id = '222222222-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), '2026-11-28', NULL, '2026-11-29 19:00:00', 14, (SELECT id FROM usuario WHERE login = '52601815906'), 'Roberto Lima', 'CHEFE', '2026-11-29 19:00:00'),
                                                                                                      (15, 'EMITIDA', NULL, NULL, NULL, '888888888-00', (SELECT id FROM medico WHERE benef_id = '333333333-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), '2026-11-29', '2026-11-30 14:45:00', NULL, 15, (SELECT id FROM usuario WHERE login = '73140628544'), 'Ana Souza', 'MEDICO', '2026-11-30 14:45:00'),
                                                                                                      (16, 'PRE_GUIA', NULL, NULL, NULL, '777777777-00', (SELECT id FROM medico WHERE benef_id = '222222222-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), '2026-12-02', NULL, NULL, NULL, NULL, NULL, NULL, NULL),
                                                                                                      (17, 'PRE_GUIA', NULL, NULL, NULL, '888888888-00', (SELECT id FROM medico WHERE benef_id = '333333333-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), '2026-12-03', NULL, NULL, NULL, NULL, NULL, NULL, NULL),
                                                                                                      (18, 'COM_PENDENCIAS', NULL, NULL, NULL, '999999999-00', (SELECT id FROM medico WHERE benef_id = '222222222-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), '2026-12-01', NULL, NULL, NULL, NULL, NULL, NULL, NULL),
                                                                                                      (19, 'VALIDADA', NULL, NULL, NULL, '123456789-00', (SELECT id FROM medico WHERE benef_id = '222222222-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), '2026-11-30', NULL, NULL, NULL, NULL, NULL, NULL, NULL),
                                                                                                      (20, 'VALIDADA', NULL, NULL, NULL, '111111111-00', (SELECT id FROM medico WHERE benef_id = '333333333-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), '2026-12-01', NULL, NULL, NULL, NULL, NULL, NULL, NULL),
                                                                                                      (21, 'VALIDADA', NULL, NULL, NULL, '777777777-01', (SELECT id FROM medico WHERE benef_id = '333333333-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), '2026-12-02', NULL, NULL, NULL, NULL, NULL, NULL, NULL),
                                                                                                      (22, 'REPROVADA', (SELECT id FROM chefe_fusex WHERE benef_id = '444444444-00'), '2026-11-27 16:00:00', 'Solicitar raio-X do joelho antes da ressonância magnética.', '888888888-00', (SELECT id FROM medico WHERE benef_id = '222222222-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), '2026-11-26', NULL, NULL, NULL, (SELECT id FROM usuario WHERE login = '52601815906'), 'Roberto Lima', 'CHEFE', '2026-11-27 16:00:00'),
                                                                                                      (23, 'APROVADA', NULL, NULL, NULL, '777777777-00', (SELECT id FROM medico WHERE benef_id = '222222222-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), '2026-11-28', '2026-11-29 10:15:00', NULL, NULL, (SELECT id FROM usuario WHERE login = '08301661305'), 'Carlos Medeiros', 'MEDICO', '2026-11-29 10:15:00'),
                                                                                                      (24, 'APROVADA', (SELECT id FROM chefe_fusex WHERE benef_id = '444444444-00'), NULL, NULL, '999999999-00', (SELECT id FROM medico WHERE benef_id = '333333333-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), '2026-11-29', NULL, '2026-12-01 08:30:00', NULL, (SELECT id FROM usuario WHERE login = '52601815906'), 'Roberto Lima', 'CHEFE', '2026-12-01 08:30:00'),
                                                                                                      (25, 'APROVADA', NULL, NULL, NULL, '123456789-00', (SELECT id FROM medico WHERE benef_id = '333333333-00'), (SELECT id FROM analista WHERE benef_id = '555555555-00'), '2026-12-01', '2026-12-02 09:40:00', NULL, NULL, (SELECT id FROM usuario WHERE login = '73140628544'), 'Ana Souza', 'MEDICO', '2026-12-02 09:40:00');

INSERT INTO pre_guia_proc (id, pre_guia_id, proc_id, ocs_id, qtd_autorizada) VALUES
                                                                                 (1, 1, 4, '98765432000111', 4),
                                                                                 (2, 2, 4, '98765432000111', 8),
                                                                                 (3, 3, 1, '12345678000199', 1),
                                                                                 (4, 3, 2, '12345678000199', 1),
                                                                                 (5, 4, 7, '11222333000144', 1),
                                                                                 (6, 4, 8, '11222333000144', 1),
                                                                                 (7, 4, 9, '11222333000144', 1),
                                                                                 (8, 5, 10, '44555666000177', 1),
                                                                                 (9, 5, 11, '44555666000177', 1),
                                                                                 (10, 6, 3, '12345678000199', 1),
                                                                                 (11, 7, 1, '12345678000199', 1),
                                                                                 (12, 7, 2, '12345678000199', 1),
                                                                                 (13, 8, 7, '11222333000144', 1),
                                                                                 (14, 8, 9, '11222333000144', 1),
                                                                                 (15, 9, 5, '98765432000111', 5),
                                                                                 (16, 10, 6, '98765432000111', 2),
                                                                                 (17, 11, 10, '44555666000177', 1),
                                                                                 (18, 11, 12, '44555666000177', 1),
                                                                                 (19, 12, 8, '11222333000144', 1),
                                                                                 (20, 12, 7, '11222333000144', 1),
                                                                                 (21, 13, 1, '12345678000199', 1),
                                                                                 (22, 13, 2, '12345678000199', 1),
                                                                                 (23, 14, 3, '12345678000199', 1),
                                                                                 (24, 15, 11, '44555666000177', 1),
                                                                                 (25, 16, 2, '12345678000199', 1),
                                                                                 (26, 17, 8, '11222333000144', 1),
                                                                                 (27, 17, 9, '11222333000144', 1),
                                                                                 (28, 18, 3, '98765432000111', 1),
                                                                                 (29, 19, 12, '44555666000177', 1),
                                                                                 (30, 20, 4, '98765432000111', 10),
                                                                                 (31, 21, 7, '11222333000144', 1),
                                                                                 (32, 21, 10, '44555666000177', 1),
                                                                                 (33, 22, 12, '44555666000177', 1),
                                                                                 (34, 23, 1, '12345678000199', 1),
                                                                                 (35, 23, 2, '12345678000199', 1),
                                                                                 (36, 24, 11, '44555666000177', 1),
                                                                                 (37, 25, 5, '98765432000111', 6);

-- 7. Atendimentos (procedimentos das guias) e sessões --------------------------------------
INSERT INTO guia_proc (id, cont_id, guia_id, qr, status, qtd_autorizada, qtd_realizada, data_validade, data_validacao) VALUES
                                                                                                                           (1, 4, 1, '3057', 'EXPIRADA', 4, 0, '2026-11-19', NULL),
                                                                                                                           (2, 4, 2, '1732', 'FATURADA', 8, 8, '2026-12-01', '2026-10-28 08:05:00'),
                                                                                                                           (3, 1, 3, '3864', 'FATURADA', 1, 1, '2026-12-04', '2026-10-08 09:20:00'),
                                                                                                                           (4, 2, 3, '6083', 'FATURADA', 1, 1, '2026-12-04', '2026-10-08 09:55:00'),
                                                                                                                           (5, 7, 4, '5440', 'FATURADA', 1, 1, '2026-12-05', '2026-10-09 07:35:00'),
                                                                                                                           (6, 8, 4, '6068', 'FATURADA', 1, 1, '2026-12-05', '2026-10-09 07:40:00'),
                                                                                                                           (7, 9, 4, '2402', 'FATURADA', 1, 1, '2026-12-05', '2026-10-09 07:45:00'),
                                                                                                                           (8, 10, 5, '9904', 'FATURADA', 1, 1, '2026-12-06', '2026-10-14 10:05:00'),
                                                                                                                           (9, 11, 5, '6958', 'FATURADA', 1, 1, '2026-12-06', '2026-10-15 13:25:00'),
                                                                                                                           (10, 3, 6, '3141', 'FATURADA', 1, 1, '2027-01-03', '2026-11-12 16:05:00'),
                                                                                                                           (11, 1, 7, '2531', 'REALIZADA', 1, 1, '2027-01-05', '2026-11-18 10:35:00'),
                                                                                                                           (12, 2, 7, '9787', 'REALIZADA', 1, 1, '2027-01-05', '2026-11-18 11:05:00'),
                                                                                                                           (13, 7, 8, '7968', 'REALIZADA', 1, 1, '2027-01-09', '2026-11-20 07:25:00'),
                                                                                                                           (14, 9, 8, '8226', 'REALIZADA', 1, 1, '2027-01-09', '2026-11-20 07:30:00'),
                                                                                                                           (15, 5, 9, '3464', 'EM_ANDAMENTO', 5, 3, '2027-01-14', NULL),
                                                                                                                           (16, 6, 10, '7930', 'EM_ANDAMENTO', 2, 2, '2027-01-17', NULL),
                                                                                                                           (17, 10, 11, '6030', 'REALIZADA', 1, 1, '2027-01-19', '2026-12-01 14:15:00'),
                                                                                                                           (18, 12, 11, '3865', 'PENDENTE', 1, 0, '2027-01-19', NULL),
                                                                                                                           (19, 8, 12, '5411', 'REALIZADA', 1, 1, '2027-01-24', '2026-12-02 07:50:00'),
                                                                                                                           (20, 7, 12, '8225', 'PENDENTE', 1, 0, '2027-01-24', NULL),
                                                                                                                           (21, 1, 13, '9604', 'PENDENTE', 1, 0, '2027-01-27', NULL),
                                                                                                                           (22, 2, 13, '3152', 'PENDENTE', 1, 0, '2027-01-27', NULL),
                                                                                                                           (23, 3, 14, '7453', 'PENDENTE', 1, 0, '2027-01-29', NULL),
                                                                                                                           (24, 11, 15, '1576', 'PENDENTE', 1, 0, '2027-01-30', NULL);

INSERT INTO sessao_procedimento (id, guia_proc_id, numero_sessao, data_realizacao, ocs_id) VALUES
                                                                                               (1, 2, 1, '2026-10-05 08:00:00', '98765432000111'),
                                                                                               (2, 2, 2, '2026-10-08 08:00:00', '98765432000111'),
                                                                                               (3, 2, 3, '2026-10-12 08:00:00', '98765432000111'),
                                                                                               (4, 2, 4, '2026-10-15 08:00:00', '98765432000111'),
                                                                                               (5, 2, 5, '2026-10-19 08:00:00', '98765432000111'),
                                                                                               (6, 2, 6, '2026-10-22 08:00:00', '98765432000111'),
                                                                                               (7, 2, 7, '2026-10-26 08:00:00', '98765432000111'),
                                                                                               (8, 2, 8, '2026-10-28 08:00:00', '98765432000111'),
                                                                                               (9, 3, 1, '2026-10-08 09:15:00', '12345678000199'),
                                                                                               (10, 4, 1, '2026-10-08 09:50:00', '12345678000199'),
                                                                                               (11, 5, 1, '2026-10-09 07:30:00', '11222333000144'),
                                                                                               (12, 6, 1, '2026-10-09 07:35:00', '11222333000144'),
                                                                                               (13, 7, 1, '2026-10-09 07:40:00', '11222333000144'),
                                                                                               (14, 8, 1, '2026-10-14 10:00:00', '44555666000177'),
                                                                                               (15, 9, 1, '2026-10-15 13:20:00', '44555666000177'),
                                                                                               (16, 10, 1, '2026-11-12 16:00:00', '12345678000199'),
                                                                                               (17, 11, 1, '2026-11-18 10:30:00', '12345678000199'),
                                                                                               (18, 12, 1, '2026-11-18 11:00:00', '12345678000199'),
                                                                                               (19, 13, 1, '2026-11-20 07:20:00', '11222333000144'),
                                                                                               (20, 14, 1, '2026-11-20 07:25:00', '11222333000144'),
                                                                                               (21, 15, 1, '2026-11-17 18:00:00', '98765432000111'),
                                                                                               (22, 15, 2, '2026-11-24 18:00:00', '98765432000111'),
                                                                                               (23, 15, 3, '2026-12-01 18:00:00', '98765432000111'),
                                                                                               (24, 16, 1, '2026-11-24 09:00:00', '98765432000111'),
                                                                                               (25, 16, 2, '2026-11-27 09:00:00', '98765432000111'),
                                                                                               (26, 17, 1, '2026-12-01 14:10:00', '44555666000177'),
                                                                                               (27, 19, 1, '2026-12-02 07:45:00', '11222333000144');

-- 8. Espelhos, faturas e itens ------------------------------------------------------------
INSERT INTO espelho (id, data_inicio, data_fim, ocs_id, funocs_id, auditor_id, atendimento_id, status,
                     data_atualizacao, motivo_reprovacao) VALUES
                                                              (1, '2026-10-01', '2026-10-31', '12345678000199', (SELECT id FROM funocs WHERE ocs_id = '12345678000199' ORDER BY id LIMIT 1), (SELECT id FROM auditor WHERE benef_id = '666666666-00'), 3, 'FATURADO', '2026-11-04 10:00:00', NULL),
    (2, '2026-10-01', '2026-10-31', '11222333000144', (SELECT id FROM funocs WHERE ocs_id = '11222333000144' ORDER BY id LIMIT 1), (SELECT id FROM auditor WHERE benef_id = '666666666-00'), 5, 'FATURADO', '2026-11-04 11:00:00', NULL),
    (3, '2026-10-01', '2026-10-31', '44555666000177', (SELECT id FROM funocs WHERE ocs_id = '44555666000177' ORDER BY id LIMIT 1), (SELECT id FROM auditor WHERE benef_id = '666666666-00'), 8, 'FATURADO', '2026-11-05 09:00:00', NULL),
    (4, '2026-10-01', '2026-10-31', '98765432000111', (SELECT id FROM funocs WHERE ocs_id = '98765432000111' ORDER BY id LIMIT 1), (SELECT id FROM auditor WHERE benef_id = '666666666-00'), 2, 'FATURADO', '2026-11-05 15:00:00', NULL),
    (5, '2026-11-01', '2026-11-30', '12345678000199', (SELECT id FROM funocs WHERE ocs_id = '12345678000199' ORDER BY id LIMIT 1), (SELECT id FROM auditor WHERE benef_id = '666666666-00'), 10, 'FATURADO', '2026-11-17 10:00:00', NULL),
    (6, '2026-11-01', '2026-11-30', '12345678000199', (SELECT id FROM funocs WHERE ocs_id = '12345678000199' ORDER BY id LIMIT 1), NULL, 11, 'EM_ABERTO', NULL, NULL),
    (7, '2026-11-01', '2026-11-30', '11222333000144', (SELECT id FROM funocs WHERE ocs_id = '11222333000144' ORDER BY id LIMIT 1), (SELECT id FROM auditor WHERE benef_id = '666666666-00'), 13, 'REPROVADO', '2026-11-25 08:00:00', 'Perfil lipídico apresentado por R$ 75,00, acima do contrato (R$ 60,00). Corrigir o valor e reenviar.');

INSERT INTO espelho_item (id, espelho_id, atendimento_id, beneficiario_id, descricao, valor) VALUES
                                                                                                 (1, 1, 3, '123456789-00', 'Consulta cardiológica', 250.00),
                                                                                                 (2, 1, 4, '123456789-00', 'Eletrocardiograma (ECG)', 90.00),
                                                                                                 (3, 2, 5, '777777777-00', 'Hemograma completo', 35.00),
                                                                                                 (4, 2, 6, '777777777-00', 'Glicemia de jejum', 18.00),
                                                                                                 (5, 2, 7, '777777777-00', 'Perfil lipídico (colesterol e triglicerídeos)', 60.00),
                                                                                                 (6, 3, 8, '888888888-00', 'Raio-X de tórax', 75.00),
                                                                                                 (7, 3, 9, '888888888-00', 'Ultrassonografia de abdome total', 180.00),
                                                                                                 (8, 4, 2, '999999999-00', 'Sessão de fisioterapia motora', 640.00),
                                                                                                 (9, 5, 10, '123456789-00', 'Ecocardiograma transtorácico', 380.00),
                                                                                                 (10, 6, 11, '111111111-00', 'Consulta cardiológica', 250.00),
                                                                                                 (11, 6, 12, '111111111-00', 'Eletrocardiograma (ECG)', 95.00),
                                                                                                 (12, 7, 13, '777777777-01', 'Hemograma completo', 35.00),
                                                                                                 (13, 7, 14, '777777777-01', 'Perfil lipídico (colesterol e triglicerídeos)', 75.00);

INSERT INTO fatura (id, guia_proc_id, esp_fat, status, data_geracao, data_encaminhamento, ocs_id, competencia) VALUES
                                                                                                                   (1, 3, 1, 'LIQUIDADA', '2026-11-05 14:00:00', '2026-11-07 09:00:00', '12345678000199', '2026-10'),
                                                                                                                   (2, 5, 2, 'APROVADA', '2026-11-05 15:00:00', '2026-11-07 09:30:00', '11222333000144', '2026-10'),
                                                                                                                   (3, 8, 3, 'ENCAMINHADA_APROVACAO', '2026-11-06 10:00:00', '2026-11-10 08:30:00', '44555666000177', '2026-10'),
                                                                                                                   (4, 2, 4, 'ATIVA', '2026-11-06 11:00:00', NULL, '98765432000111', '2026-10'),
                                                                                                                   (5, 10, 5, 'ATIVA', '2026-11-17 10:00:00', NULL, '12345678000199', '2026-11');

INSERT INTO item_fatura (id, fatura_id, espelho_item_id, valor_apresentado, valor_contratado, divergencia_valor) VALUES
                                                                                                                     (1, 1, 1, 250.00, 250.00, 0.00),
                                                                                                                     (2, 1, 2, 90.00, 90.00, 0.00),
                                                                                                                     (3, 2, 3, 35.00, 35.00, 0.00),
                                                                                                                     (4, 2, 4, 18.00, 18.00, 0.00),
                                                                                                                     (5, 2, 5, 60.00, 60.00, 0.00),
                                                                                                                     (6, 3, 6, 75.00, 75.00, 0.00),
                                                                                                                     (7, 3, 7, 180.00, 180.00, 0.00),
                                                                                                                     (8, 4, 8, 640.00, 640.00, 0.00),
                                                                                                                     (9, 5, 9, 380.00, 380.00, 0.00);

-- 9. Histórico (linha do tempo das guias, espelhos e faturas) ------------------------------
INSERT INTO historico_status (entidade_tipo, entidade_id, status_anterior, status_novo, data, origem, usuario_id, usuario_nome) VALUES
                                                                                                                                    ('PRE_GUIA', 1, NULL, 'PRE_GUIA', '2026-09-18 09:00:00', 'criacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 1, 'PRE_GUIA', 'VALIDADA', '2026-09-18 09:20:00', 'validacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 1, 'VALIDADA', 'APROVADA', '2026-09-19 14:00:00', 'aprovacao-medico', (SELECT id FROM usuario WHERE login = '73140628544'), 'Ana Souza'),
                                                                                                                                    ('GUIA', 1, NULL, 'EMITIDA', '2026-09-20 10:00:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('GUIA_PROC', 1, NULL, 'PENDENTE', '2026-09-20 10:00:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 1, 'APROVADA', 'EMITIDA', '2026-09-20 10:00:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 2, NULL, 'PRE_GUIA', '2026-09-30 08:30:00', 'criacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 2, 'PRE_GUIA', 'VALIDADA', '2026-09-30 08:50:00', 'validacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 2, 'VALIDADA', 'APROVADA', '2026-10-01 13:30:00', 'aprovacao-chefe', (SELECT id FROM usuario WHERE login = '52601815906'), 'Roberto Lima'),
                                                                                                                                    ('GUIA', 2, NULL, 'EMITIDA', '2026-10-02 09:30:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('GUIA_PROC', 2, NULL, 'PENDENTE', '2026-10-02 09:30:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 2, 'APROVADA', 'EMITIDA', '2026-10-02 09:30:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 3, NULL, 'PRE_GUIA', '2026-10-03 13:00:00', 'criacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 3, 'PRE_GUIA', 'VALIDADA', '2026-10-03 13:20:00', 'validacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 4, NULL, 'PRE_GUIA', '2026-10-04 10:00:00', 'criacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 4, 'PRE_GUIA', 'VALIDADA', '2026-10-04 10:20:00', 'validacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 3, 'VALIDADA', 'APROVADA', '2026-10-04 18:00:00', 'aprovacao-medico', (SELECT id FROM usuario WHERE login = '08301661305'), 'Carlos Medeiros'),
                                                                                                                                    ('GUIA_PROC', 2, 'PENDENTE', 'EM_ANDAMENTO', '2026-10-05 08:00:00', 'registro-sessao', (SELECT id FROM usuario WHERE login = '45091836233'), 'Recepção · Clínica 2 - Fisioterapia'),
                                                                                                                                    ('GUIA', 3, NULL, 'EMITIDA', '2026-10-05 14:00:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('GUIA_PROC', 3, NULL, 'PENDENTE', '2026-10-05 14:00:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('GUIA_PROC', 4, NULL, 'PENDENTE', '2026-10-05 14:00:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 3, 'APROVADA', 'EMITIDA', '2026-10-05 14:00:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 5, NULL, 'PRE_GUIA', '2026-10-05 14:30:00', 'criacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 5, 'PRE_GUIA', 'VALIDADA', '2026-10-05 14:50:00', 'validacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 4, 'VALIDADA', 'APROVADA', '2026-10-05 15:00:00', 'aprovacao-medico', (SELECT id FROM usuario WHERE login = '73140628544'), 'Ana Souza'),
                                                                                                                                    ('GUIA', 4, NULL, 'EMITIDA', '2026-10-06 11:00:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('GUIA_PROC', 5, NULL, 'PENDENTE', '2026-10-06 11:00:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('GUIA_PROC', 6, NULL, 'PENDENTE', '2026-10-06 11:00:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('GUIA_PROC', 7, NULL, 'PENDENTE', '2026-10-06 11:00:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 4, 'APROVADA', 'EMITIDA', '2026-10-06 11:00:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 5, 'VALIDADA', 'APROVADA', '2026-10-06 19:30:00', 'aprovacao-chefe', (SELECT id FROM usuario WHERE login = '52601815906'), 'Roberto Lima'),
                                                                                                                                    ('GUIA', 5, NULL, 'EMITIDA', '2026-10-07 15:30:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('GUIA_PROC', 8, NULL, 'PENDENTE', '2026-10-07 15:30:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('GUIA_PROC', 9, NULL, 'PENDENTE', '2026-10-07 15:30:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 5, 'APROVADA', 'EMITIDA', '2026-10-07 15:30:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('GUIA_PROC', 3, 'PENDENTE', 'REALIZADA', '2026-10-08 09:20:00', 'validacao-qrcode', (SELECT id FROM usuario WHERE login = '62819482112'), 'Recepção · Clínica 1 - Cardiologia'),
                                                                                                                                    ('GUIA', 3, 'EMITIDA', 'FINALIZADA', '2026-10-08 09:55:00', 'validacao-qrcode', (SELECT id FROM usuario WHERE login = '62819482112'), 'Recepção · Clínica 1 - Cardiologia'),
                                                                                                                                    ('GUIA_PROC', 4, 'PENDENTE', 'REALIZADA', '2026-10-08 09:55:00', 'validacao-qrcode', (SELECT id FROM usuario WHERE login = '62819482112'), 'Recepção · Clínica 1 - Cardiologia'),
                                                                                                                                    ('GUIA_PROC', 5, 'PENDENTE', 'REALIZADA', '2026-10-09 07:35:00', 'validacao-qrcode', (SELECT id FROM usuario WHERE login = '28675310471'), 'Recepção · Clínica 3 - Laboratório de Análises Clínicas'),
                                                                                                                                    ('GUIA_PROC', 6, 'PENDENTE', 'REALIZADA', '2026-10-09 07:40:00', 'validacao-qrcode', (SELECT id FROM usuario WHERE login = '28675310471'), 'Recepção · Clínica 3 - Laboratório de Análises Clínicas'),
                                                                                                                                    ('GUIA', 4, 'EMITIDA', 'FINALIZADA', '2026-10-09 07:45:00', 'validacao-qrcode', (SELECT id FROM usuario WHERE login = '28675310471'), 'Recepção · Clínica 3 - Laboratório de Análises Clínicas'),
                                                                                                                                    ('GUIA_PROC', 7, 'PENDENTE', 'REALIZADA', '2026-10-09 07:45:00', 'validacao-qrcode', (SELECT id FROM usuario WHERE login = '28675310471'), 'Recepção · Clínica 3 - Laboratório de Análises Clínicas'),
                                                                                                                                    ('GUIA_PROC', 8, 'PENDENTE', 'REALIZADA', '2026-10-14 10:05:00', 'validacao-qrcode', (SELECT id FROM usuario WHERE login = '31415926590'), 'Recepção · Clínica 4 - Diagnóstico por Imagem'),
                                                                                                                                    ('GUIA', 5, 'EMITIDA', 'FINALIZADA', '2026-10-15 13:25:00', 'validacao-qrcode', (SELECT id FROM usuario WHERE login = '31415926590'), 'Recepção · Clínica 4 - Diagnóstico por Imagem'),
                                                                                                                                    ('GUIA_PROC', 9, 'PENDENTE', 'REALIZADA', '2026-10-15 13:25:00', 'validacao-qrcode', (SELECT id FROM usuario WHERE login = '31415926590'), 'Recepção · Clínica 4 - Diagnóstico por Imagem'),
                                                                                                                                    ('GUIA', 2, 'EMITIDA', 'FINALIZADA', '2026-10-28 08:05:00', 'validacao-qrcode', (SELECT id FROM usuario WHERE login = '45091836233'), 'Recepção · Clínica 2 - Fisioterapia'),
                                                                                                                                    ('GUIA_PROC', 2, 'EM_ANDAMENTO', 'REALIZADA', '2026-10-28 08:05:00', 'validacao-qrcode', (SELECT id FROM usuario WHERE login = '45091836233'), 'Recepção · Clínica 2 - Fisioterapia'),
                                                                                                                                    ('PRE_GUIA', 6, NULL, 'PRE_GUIA', '2026-11-02 09:10:00', 'criacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 6, 'PRE_GUIA', 'VALIDADA', '2026-11-02 09:30:00', 'validacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('ESPELHO', 1, NULL, 'EM_ABERTO', '2026-11-03 10:00:00', 'criacao-espelho', (SELECT id FROM usuario WHERE login = '62819482112'), 'Recepção · Clínica 1 - Cardiologia'),
                                                                                                                                    ('ESPELHO', 2, NULL, 'EM_ABERTO', '2026-11-03 11:00:00', 'criacao-espelho', (SELECT id FROM usuario WHERE login = '28675310471'), 'Recepção · Clínica 3 - Laboratório de Análises Clínicas'),
                                                                                                                                    ('PRE_GUIA', 6, 'VALIDADA', 'APROVADA', '2026-11-03 14:10:00', 'aprovacao-medico', (SELECT id FROM usuario WHERE login = '08301661305'), 'Carlos Medeiros'),
                                                                                                                                    ('PRE_GUIA', 7, NULL, 'PRE_GUIA', '2026-11-04 08:00:00', 'criacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 7, 'PRE_GUIA', 'VALIDADA', '2026-11-04 08:20:00', 'validacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('ESPELHO', 3, NULL, 'EM_ABERTO', '2026-11-04 09:00:00', 'criacao-espelho', (SELECT id FROM usuario WHERE login = '31415926590'), 'Recepção · Clínica 4 - Diagnóstico por Imagem'),
                                                                                                                                    ('ESPELHO', 1, 'EM_ABERTO', 'APROVADO', '2026-11-04 10:00:00', 'auditoria-aprovacao', (SELECT id FROM usuario WHERE login = '99603082430'), 'Paulo Andrade'),
                                                                                                                                    ('ESPELHO', 1, 'APROVADO', 'FATURADO', '2026-11-04 10:00:00', 'inclusao-na-fatura', (SELECT id FROM usuario WHERE login = '99603082430'), 'Paulo Andrade'),
                                                                                                                                    ('GUIA_PROC', 3, 'REALIZADA', 'FATURADA', '2026-11-04 10:00:00', 'inclusao-na-fatura', (SELECT id FROM usuario WHERE login = '99603082430'), 'Paulo Andrade'),
                                                                                                                                    ('GUIA_PROC', 4, 'REALIZADA', 'FATURADA', '2026-11-04 10:00:00', 'inclusao-na-fatura', (SELECT id FROM usuario WHERE login = '99603082430'), 'Paulo Andrade'),
                                                                                                                                    ('GUIA', 6, NULL, 'EMITIDA', '2026-11-04 10:10:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('GUIA_PROC', 10, NULL, 'PENDENTE', '2026-11-04 10:10:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 6, 'APROVADA', 'EMITIDA', '2026-11-04 10:10:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('ESPELHO', 2, 'EM_ABERTO', 'APROVADO', '2026-11-04 11:00:00', 'auditoria-aprovacao', (SELECT id FROM usuario WHERE login = '99603082430'), 'Paulo Andrade'),
                                                                                                                                    ('ESPELHO', 2, 'APROVADO', 'FATURADO', '2026-11-04 11:00:00', 'inclusao-na-fatura', (SELECT id FROM usuario WHERE login = '99603082430'), 'Paulo Andrade'),
                                                                                                                                    ('GUIA_PROC', 5, 'REALIZADA', 'FATURADA', '2026-11-04 11:00:00', 'inclusao-na-fatura', (SELECT id FROM usuario WHERE login = '99603082430'), 'Paulo Andrade'),
                                                                                                                                    ('GUIA_PROC', 6, 'REALIZADA', 'FATURADA', '2026-11-04 11:00:00', 'inclusao-na-fatura', (SELECT id FROM usuario WHERE login = '99603082430'), 'Paulo Andrade'),
                                                                                                                                    ('GUIA_PROC', 7, 'REALIZADA', 'FATURADA', '2026-11-04 11:00:00', 'inclusao-na-fatura', (SELECT id FROM usuario WHERE login = '99603082430'), 'Paulo Andrade'),
                                                                                                                                    ('ESPELHO', 4, NULL, 'EM_ABERTO', '2026-11-04 15:00:00', 'criacao-espelho', (SELECT id FROM usuario WHERE login = '45091836233'), 'Recepção · Clínica 2 - Fisioterapia'),
                                                                                                                                    ('ESPELHO', 3, 'EM_ABERTO', 'APROVADO', '2026-11-05 09:00:00', 'auditoria-aprovacao', (SELECT id FROM usuario WHERE login = '99603082430'), 'Paulo Andrade'),
                                                                                                                                    ('ESPELHO', 3, 'APROVADO', 'FATURADO', '2026-11-05 09:00:00', 'inclusao-na-fatura', (SELECT id FROM usuario WHERE login = '99603082430'), 'Paulo Andrade'),
                                                                                                                                    ('GUIA_PROC', 8, 'REALIZADA', 'FATURADA', '2026-11-05 09:00:00', 'inclusao-na-fatura', (SELECT id FROM usuario WHERE login = '99603082430'), 'Paulo Andrade'),
                                                                                                                                    ('GUIA_PROC', 9, 'REALIZADA', 'FATURADA', '2026-11-05 09:00:00', 'inclusao-na-fatura', (SELECT id FROM usuario WHERE login = '99603082430'), 'Paulo Andrade'),
                                                                                                                                    ('PRE_GUIA', 7, 'VALIDADA', 'APROVADA', '2026-11-05 13:00:00', 'aprovacao-chefe', (SELECT id FROM usuario WHERE login = '52601815906'), 'Roberto Lima'),
                                                                                                                                    ('FATURA', 1, NULL, 'ATIVA', '2026-11-05 14:00:00', 'aprovacao-do-espelho', (SELECT id FROM usuario WHERE login = '99603082430'), 'Paulo Andrade'),
                                                                                                                                    ('ESPELHO', 4, 'EM_ABERTO', 'APROVADO', '2026-11-05 15:00:00', 'auditoria-aprovacao', (SELECT id FROM usuario WHERE login = '99603082430'), 'Paulo Andrade'),
                                                                                                                                    ('ESPELHO', 4, 'APROVADO', 'FATURADO', '2026-11-05 15:00:00', 'inclusao-na-fatura', (SELECT id FROM usuario WHERE login = '99603082430'), 'Paulo Andrade'),
                                                                                                                                    ('FATURA', 2, NULL, 'ATIVA', '2026-11-05 15:00:00', 'aprovacao-do-espelho', (SELECT id FROM usuario WHERE login = '99603082430'), 'Paulo Andrade'),
                                                                                                                                    ('GUIA_PROC', 2, 'REALIZADA', 'FATURADA', '2026-11-05 15:00:00', 'inclusao-na-fatura', (SELECT id FROM usuario WHERE login = '99603082430'), 'Paulo Andrade'),
                                                                                                                                    ('GUIA', 7, NULL, 'EMITIDA', '2026-11-06 09:00:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('GUIA_PROC', 11, NULL, 'PENDENTE', '2026-11-06 09:00:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('GUIA_PROC', 12, NULL, 'PENDENTE', '2026-11-06 09:00:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 7, 'APROVADA', 'EMITIDA', '2026-11-06 09:00:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('FATURA', 3, NULL, 'ATIVA', '2026-11-06 10:00:00', 'aprovacao-do-espelho', (SELECT id FROM usuario WHERE login = '99603082430'), 'Paulo Andrade'),
                                                                                                                                    ('FATURA', 4, NULL, 'ATIVA', '2026-11-06 11:00:00', 'aprovacao-do-espelho', (SELECT id FROM usuario WHERE login = '99603082430'), 'Paulo Andrade'),
                                                                                                                                    ('FATURA', 1, 'ATIVA', 'ENCAMINHADA_APROVACAO', '2026-11-07 09:00:00', 'encaminhamento-para-aprovacao', (SELECT id FROM usuario WHERE login = '99603082430'), 'Paulo Andrade'),
                                                                                                                                    ('FATURA', 2, 'ATIVA', 'ENCAMINHADA_APROVACAO', '2026-11-07 09:30:00', 'encaminhamento-para-aprovacao', (SELECT id FROM usuario WHERE login = '99603082430'), 'Paulo Andrade'),
                                                                                                                                    ('PRE_GUIA', 8, NULL, 'PRE_GUIA', '2026-11-08 12:45:00', 'criacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 8, 'PRE_GUIA', 'VALIDADA', '2026-11-08 13:05:00', 'validacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 8, 'VALIDADA', 'APROVADA', '2026-11-09 17:45:00', 'aprovacao-medico', (SELECT id FROM usuario WHERE login = '73140628544'), 'Ana Souza'),
                                                                                                                                    ('FATURA', 3, 'ATIVA', 'ENCAMINHADA_APROVACAO', '2026-11-10 08:30:00', 'encaminhamento-para-aprovacao', (SELECT id FROM usuario WHERE login = '99603082430'), 'Paulo Andrade'),
                                                                                                                                    ('GUIA', 8, NULL, 'EMITIDA', '2026-11-10 13:45:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('GUIA_PROC', 13, NULL, 'PENDENTE', '2026-11-10 13:45:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('GUIA_PROC', 14, NULL, 'PENDENTE', '2026-11-10 13:45:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 8, 'APROVADA', 'EMITIDA', '2026-11-10 13:45:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('FATURA', 1, 'ENCAMINHADA_APROVACAO', 'APROVADA', '2026-11-12 10:00:00', 'aprovacao-da-fatura', (SELECT id FROM usuario WHERE login = '99603082430'), 'Paulo Andrade'),
                                                                                                                                    ('GUIA', 6, 'EMITIDA', 'FINALIZADA', '2026-11-12 16:05:00', 'validacao-qrcode', (SELECT id FROM usuario WHERE login = '62819482112'), 'Recepção · Clínica 1 - Cardiologia'),
                                                                                                                                    ('GUIA_PROC', 10, 'PENDENTE', 'REALIZADA', '2026-11-12 16:05:00', 'validacao-qrcode', (SELECT id FROM usuario WHERE login = '62819482112'), 'Recepção · Clínica 1 - Cardiologia'),
                                                                                                                                    ('PRE_GUIA', 9, NULL, 'PRE_GUIA', '2026-11-13 07:40:00', 'criacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 9, 'PRE_GUIA', 'VALIDADA', '2026-11-13 08:00:00', 'validacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('FATURA', 2, 'ENCAMINHADA_APROVACAO', 'APROVADA', '2026-11-14 11:00:00', 'aprovacao-da-fatura', (SELECT id FROM usuario WHERE login = '99603082430'), 'Paulo Andrade'),
                                                                                                                                    ('PRE_GUIA', 9, 'VALIDADA', 'APROVADA', '2026-11-14 12:40:00', 'aprovacao-medico', (SELECT id FROM usuario WHERE login = '73140628544'), 'Ana Souza'),
                                                                                                                                    ('GUIA', 9, NULL, 'EMITIDA', '2026-11-15 08:40:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('GUIA_PROC', 15, NULL, 'PENDENTE', '2026-11-15 08:40:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 9, 'APROVADA', 'EMITIDA', '2026-11-15 08:40:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('ESPELHO', 5, NULL, 'EM_ABERTO', '2026-11-16 10:00:00', 'criacao-espelho', (SELECT id FROM usuario WHERE login = '62819482112'), 'Recepção · Clínica 1 - Cardiologia'),
                                                                                                                                    ('PRE_GUIA', 10, NULL, 'PRE_GUIA', '2026-11-16 15:20:00', 'criacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 10, 'PRE_GUIA', 'VALIDADA', '2026-11-16 15:40:00', 'validacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('ESPELHO', 5, 'EM_ABERTO', 'APROVADO', '2026-11-17 10:00:00', 'auditoria-aprovacao', (SELECT id FROM usuario WHERE login = '99603082430'), 'Paulo Andrade'),
                                                                                                                                    ('ESPELHO', 5, 'APROVADO', 'FATURADO', '2026-11-17 10:00:00', 'inclusao-na-fatura', (SELECT id FROM usuario WHERE login = '99603082430'), 'Paulo Andrade'),
                                                                                                                                    ('FATURA', 5, NULL, 'ATIVA', '2026-11-17 10:00:00', 'aprovacao-do-espelho', (SELECT id FROM usuario WHERE login = '99603082430'), 'Paulo Andrade'),
                                                                                                                                    ('GUIA_PROC', 10, 'REALIZADA', 'FATURADA', '2026-11-17 10:00:00', 'inclusao-na-fatura', (SELECT id FROM usuario WHERE login = '99603082430'), 'Paulo Andrade'),
                                                                                                                                    ('GUIA_PROC', 15, 'PENDENTE', 'EM_ANDAMENTO', '2026-11-17 18:00:00', 'registro-sessao', (SELECT id FROM usuario WHERE login = '45091836233'), 'Recepção · Clínica 2 - Fisioterapia'),
                                                                                                                                    ('PRE_GUIA', 10, 'VALIDADA', 'APROVADA', '2026-11-17 20:20:00', 'aprovacao-chefe', (SELECT id FROM usuario WHERE login = '52601815906'), 'Roberto Lima'),
                                                                                                                                    ('PRE_GUIA', 11, NULL, 'PRE_GUIA', '2026-11-18 09:00:00', 'criacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 11, 'PRE_GUIA', 'VALIDADA', '2026-11-18 09:20:00', 'validacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('GUIA_PROC', 11, 'PENDENTE', 'REALIZADA', '2026-11-18 10:35:00', 'validacao-qrcode', (SELECT id FROM usuario WHERE login = '62819482112'), 'Recepção · Clínica 1 - Cardiologia'),
                                                                                                                                    ('GUIA', 7, 'EMITIDA', 'FINALIZADA', '2026-11-18 11:05:00', 'validacao-qrcode', (SELECT id FROM usuario WHERE login = '62819482112'), 'Recepção · Clínica 1 - Cardiologia'),
                                                                                                                                    ('GUIA_PROC', 12, 'PENDENTE', 'REALIZADA', '2026-11-18 11:05:00', 'validacao-qrcode', (SELECT id FROM usuario WHERE login = '62819482112'), 'Recepção · Clínica 1 - Cardiologia'),
                                                                                                                                    ('GUIA', 10, NULL, 'EMITIDA', '2026-11-18 16:20:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('GUIA_PROC', 16, NULL, 'PENDENTE', '2026-11-18 16:20:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 10, 'APROVADA', 'EMITIDA', '2026-11-18 16:20:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 11, 'VALIDADA', 'APROVADA', '2026-11-19 14:00:00', 'aprovacao-medico', (SELECT id FROM usuario WHERE login = '08301661305'), 'Carlos Medeiros'),
                                                                                                                                    ('GUIA', 1, 'EMITIDA', 'EXPIRADA', '2026-11-20 01:00:00', 'expiracao-de-guias', NULL, NULL),
                                                                                                                                    ('GUIA_PROC', 1, 'PENDENTE', 'EXPIRADA', '2026-11-20 01:00:00', 'expiracao-de-guias', NULL, NULL),
                                                                                                                                    ('GUIA_PROC', 13, 'PENDENTE', 'REALIZADA', '2026-11-20 07:25:00', 'validacao-qrcode', (SELECT id FROM usuario WHERE login = '28675310471'), 'Recepção · Clínica 3 - Laboratório de Análises Clínicas'),
                                                                                                                                    ('GUIA', 8, 'EMITIDA', 'FINALIZADA', '2026-11-20 07:30:00', 'validacao-qrcode', (SELECT id FROM usuario WHERE login = '28675310471'), 'Recepção · Clínica 3 - Laboratório de Análises Clínicas'),
                                                                                                                                    ('GUIA_PROC', 14, 'PENDENTE', 'REALIZADA', '2026-11-20 07:30:00', 'validacao-qrcode', (SELECT id FROM usuario WHERE login = '28675310471'), 'Recepção · Clínica 3 - Laboratório de Análises Clínicas'),
                                                                                                                                    ('GUIA', 11, NULL, 'EMITIDA', '2026-11-20 10:00:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('GUIA_PROC', 17, NULL, 'PENDENTE', '2026-11-20 10:00:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('GUIA_PROC', 18, NULL, 'PENDENTE', '2026-11-20 10:00:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 11, 'APROVADA', 'EMITIDA', '2026-11-20 10:00:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('FATURA', 1, 'APROVADA', 'LIQUIDADA', '2026-11-20 16:00:00', 'liquidacao-da-fatura', (SELECT id FROM usuario WHERE login = '52601815906'), 'Roberto Lima'),
                                                                                                                                    ('PRE_GUIA', 12, NULL, 'PRE_GUIA', '2026-11-23 08:20:00', 'criacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 12, 'PRE_GUIA', 'VALIDADA', '2026-11-23 08:40:00', 'validacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('ESPELHO', 7, NULL, 'EM_ABERTO', '2026-11-24 08:00:00', 'criacao-espelho', (SELECT id FROM usuario WHERE login = '28675310471'), 'Recepção · Clínica 3 - Laboratório de Análises Clínicas'),
                                                                                                                                    ('GUIA_PROC', 16, 'PENDENTE', 'EM_ANDAMENTO', '2026-11-24 09:00:00', 'registro-sessao', (SELECT id FROM usuario WHERE login = '45091836233'), 'Recepção · Clínica 2 - Fisioterapia'),
                                                                                                                                    ('PRE_GUIA', 12, 'VALIDADA', 'APROVADA', '2026-11-24 13:20:00', 'aprovacao-medico', (SELECT id FROM usuario WHERE login = '73140628544'), 'Ana Souza'),
                                                                                                                                    ('ESPELHO', 7, 'EM_ABERTO', 'REPROVADO', '2026-11-25 08:00:00', 'auditoria-reprovacao', (SELECT id FROM usuario WHERE login = '99603082430'), 'Paulo Andrade'),
                                                                                                                                    ('GUIA', 12, NULL, 'EMITIDA', '2026-11-25 09:20:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('GUIA_PROC', 19, NULL, 'PENDENTE', '2026-11-25 09:20:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('GUIA_PROC', 20, NULL, 'PENDENTE', '2026-11-25 09:20:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 12, 'APROVADA', 'EMITIDA', '2026-11-25 09:20:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 22, NULL, 'PRE_GUIA', '2026-11-26 10:00:00', 'criacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 22, 'PRE_GUIA', 'VALIDADA', '2026-11-26 10:15:00', 'validacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 13, NULL, 'PRE_GUIA', '2026-11-26 10:30:00', 'criacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 13, 'PRE_GUIA', 'VALIDADA', '2026-11-26 10:50:00', 'validacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 13, 'VALIDADA', 'APROVADA', '2026-11-27 15:30:00', 'aprovacao-medico', (SELECT id FROM usuario WHERE login = '08301661305'), 'Carlos Medeiros'),
                                                                                                                                    ('PRE_GUIA', 22, 'VALIDADA', 'REPROVADA', '2026-11-27 16:00:00', 'reprovacao-pre-guia', (SELECT id FROM usuario WHERE login = '52601815906'), 'Roberto Lima'),
                                                                                                                                    ('PRE_GUIA', 23, NULL, 'PRE_GUIA', '2026-11-28 09:00:00', 'criacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 23, 'PRE_GUIA', 'VALIDADA', '2026-11-28 09:15:00', 'validacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('GUIA', 13, NULL, 'EMITIDA', '2026-11-28 11:30:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('GUIA_PROC', 21, NULL, 'PENDENTE', '2026-11-28 11:30:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('GUIA_PROC', 22, NULL, 'PENDENTE', '2026-11-28 11:30:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 13, 'APROVADA', 'EMITIDA', '2026-11-28 11:30:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 14, NULL, 'PRE_GUIA', '2026-11-28 14:00:00', 'criacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 14, 'PRE_GUIA', 'VALIDADA', '2026-11-28 14:20:00', 'validacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 15, NULL, 'PRE_GUIA', '2026-11-29 09:45:00', 'criacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 15, 'PRE_GUIA', 'VALIDADA', '2026-11-29 10:05:00', 'validacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 23, 'VALIDADA', 'APROVADA', '2026-11-29 10:15:00', 'aprovacao-medico', (SELECT id FROM usuario WHERE login = '08301661305'), 'Carlos Medeiros'),
                                                                                                                                    ('PRE_GUIA', 24, NULL, 'PRE_GUIA', '2026-11-29 11:00:00', 'criacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 24, 'PRE_GUIA', 'VALIDADA', '2026-11-29 11:15:00', 'validacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 14, 'VALIDADA', 'APROVADA', '2026-11-29 19:00:00', 'aprovacao-chefe', (SELECT id FROM usuario WHERE login = '52601815906'), 'Roberto Lima'),
                                                                                                                                    ('PRE_GUIA', 19, NULL, 'PRE_GUIA', '2026-11-30 09:00:00', 'criacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 19, 'PRE_GUIA', 'VALIDADA', '2026-11-30 09:15:00', 'validacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 15, 'VALIDADA', 'APROVADA', '2026-11-30 14:45:00', 'aprovacao-medico', (SELECT id FROM usuario WHERE login = '73140628544'), 'Ana Souza'),
                                                                                                                                    ('GUIA', 14, NULL, 'EMITIDA', '2026-11-30 15:00:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('GUIA_PROC', 23, NULL, 'PENDENTE', '2026-11-30 15:00:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 14, 'APROVADA', 'EMITIDA', '2026-11-30 15:00:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 24, 'VALIDADA', 'APROVADA', '2026-12-01 08:30:00', 'aprovacao-chefe', (SELECT id FROM usuario WHERE login = '52601815906'), 'Roberto Lima'),
                                                                                                                                    ('ESPELHO', 6, NULL, 'EM_ABERTO', '2026-12-01 09:30:00', 'criacao-espelho', (SELECT id FROM usuario WHERE login = '62819482112'), 'Recepção · Clínica 1 - Cardiologia'),
                                                                                                                                    ('PRE_GUIA', 18, NULL, 'PRE_GUIA', '2026-12-01 10:00:00', 'criacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 18, 'PRE_GUIA', 'COM_PENDENCIAS', '2026-12-01 10:15:00', 'validacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('GUIA', 15, NULL, 'EMITIDA', '2026-12-01 10:45:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('GUIA_PROC', 24, NULL, 'PENDENTE', '2026-12-01 10:45:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 15, 'APROVADA', 'EMITIDA', '2026-12-01 10:45:00', 'emissao-da-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 20, NULL, 'PRE_GUIA', '2026-12-01 14:00:00', 'criacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('GUIA_PROC', 17, 'PENDENTE', 'REALIZADA', '2026-12-01 14:15:00', 'validacao-qrcode', (SELECT id FROM usuario WHERE login = '31415926590'), 'Recepção · Clínica 4 - Diagnóstico por Imagem'),
                                                                                                                                    ('PRE_GUIA', 20, 'PRE_GUIA', 'VALIDADA', '2026-12-01 14:15:00', 'validacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 25, NULL, 'PRE_GUIA', '2026-12-01 16:00:00', 'criacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 25, 'PRE_GUIA', 'VALIDADA', '2026-12-01 16:15:00', 'validacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('GUIA_PROC', 19, 'PENDENTE', 'REALIZADA', '2026-12-02 07:50:00', 'validacao-qrcode', (SELECT id FROM usuario WHERE login = '28675310471'), 'Recepção · Clínica 3 - Laboratório de Análises Clínicas'),
                                                                                                                                    ('PRE_GUIA', 25, 'VALIDADA', 'APROVADA', '2026-12-02 09:40:00', 'aprovacao-medico', (SELECT id FROM usuario WHERE login = '73140628544'), 'Ana Souza'),
                                                                                                                                    ('PRE_GUIA', 21, NULL, 'PRE_GUIA', '2026-12-02 10:30:00', 'criacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 21, 'PRE_GUIA', 'VALIDADA', '2026-12-02 10:45:00', 'validacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 16, NULL, 'PRE_GUIA', '2026-12-02 15:00:00', 'criacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa'),
                                                                                                                                    ('PRE_GUIA', 17, NULL, 'PRE_GUIA', '2026-12-03 08:10:00', 'criacao-pre-guia', (SELECT id FROM usuario WHERE login = '18609139034'), 'Mariana Costa');

-- 10. Próximos cadastros feitos pelas telas continuam depois dos IDs fixos ------------------
SELECT setval(pg_get_serial_sequence('procedimento', 'id'), (SELECT MAX(id) FROM procedimento));
SELECT setval(pg_get_serial_sequence('contrato', 'id'), (SELECT MAX(id) FROM contrato));
SELECT setval(pg_get_serial_sequence('guia', 'id'), (SELECT MAX(id) FROM guia));
SELECT setval(pg_get_serial_sequence('pre_guia', 'id'), (SELECT MAX(id) FROM pre_guia));
SELECT setval(pg_get_serial_sequence('pre_guia_proc', 'id'), (SELECT MAX(id) FROM pre_guia_proc));
SELECT setval(pg_get_serial_sequence('guia_proc', 'id'), (SELECT MAX(id) FROM guia_proc));
SELECT setval(pg_get_serial_sequence('sessao_procedimento', 'id'), (SELECT MAX(id) FROM sessao_procedimento));
SELECT setval(pg_get_serial_sequence('espelho', 'id'), (SELECT MAX(id) FROM espelho));
SELECT setval(pg_get_serial_sequence('espelho_item', 'id'), (SELECT MAX(id) FROM espelho_item));
SELECT setval(pg_get_serial_sequence('fatura', 'id'), (SELECT MAX(id) FROM fatura));
SELECT setval(pg_get_serial_sequence('item_fatura', 'id'), (SELECT MAX(id) FROM item_fatura));

COMMIT;

-- 11. Códigos para copiar e colar na tela de baixa da OCS ----------------------------------
SELECT o.nome AS ocs, f.login AS login_da_ocs, b.nome AS beneficiario, p.nome AS procedimento,
       gp.qtd_realizada || '/' || gp.qtd_autorizada AS sessoes, gp.status, gp.qr AS codigo_qr
FROM guia_proc gp
         JOIN guia g ON g.id = gp.guia_id
         JOIN beneficiario b ON b.preccp = g.benf_id
         JOIN contrato c ON c.id = gp.cont_id
         JOIN procedimento p ON p.id = c.proc_id
         JOIN ocs o ON o.cnpj = c.ocs_id
         LEFT JOIN LATERAL (SELECT u.login FROM funocs fo JOIN usuario u ON u.id = fo.usuario_id
                            WHERE fo.ocs_id = o.cnpj ORDER BY fo.id LIMIT 1) f ON TRUE
WHERE gp.status IN ('PENDENTE', 'EM_ANDAMENTO')
ORDER BY o.nome, gp.id;