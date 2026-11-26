
DROP VIEW IF EXISTS vw_painel_principal CASCADE;
DROP VIEW IF EXISTS vw_cronograma_partidas CASCADE;
DROP TABLE IF EXISTS historico_partidas CASCADE;
DROP TABLE IF EXISTS partidas CASCADE;
DROP TABLE IF EXISTS torneios CASCADE;
DROP TABLE IF EXISTS jogos CASCADE;
DROP TABLE IF EXISTS jogadores CASCADE;

CREATE TABLE jogadores (
    id_jogador SERIAL PRIMARY KEY,
    nickname VARCHAR(50) NOT NULL UNIQUE,
    email VARCHAR(100) NOT NULL UNIQUE,
    senha TEXT NOT NULL,
    ativo BOOLEAN NOT NULL DEFAULT TRUE,
    data_cadastro TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP
);

CREATE TABLE jogos (
    id_jogo SERIAL PRIMARY KEY,
    nome VARCHAR(100) NOT NULL UNIQUE,
    categoria VARCHAR(50) NOT NULL,
    descricao TEXT
);

CREATE TABLE torneios (
    id_torneio SERIAL PRIMARY KEY,
    nome VARCHAR(100) NOT NULL UNIQUE,
    data_inicio DATE NOT NULL,
    data_fim DATE NOT NULL,
    status VARCHAR(20) NOT NULL DEFAULT 'Inscrições',
    CONSTRAINT chk_datas_torneio CHECK (data_fim >= data_inicio),
    CONSTRAINT chk_status_torneio CHECK (
        status IN ('Inscrições', 'Em andamento', 'Finalizado')
    )
);

CREATE TABLE partidas (
    id_partida SERIAL PRIMARY KEY,
    titulo VARCHAR(100) NOT NULL,
    id_jogador INTEGER NOT NULL,
    id_jogo INTEGER NOT NULL,
    id_torneio INTEGER NOT NULL,
    data_agendamento TIMESTAMP NOT NULL,
    data_criacao TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    status VARCHAR(20) NOT NULL DEFAULT 'Agendada',
    resultado VARCHAR(100),
    CONSTRAINT fk_partida_jogador
        FOREIGN KEY (id_jogador) REFERENCES jogadores(id_jogador),
    CONSTRAINT fk_partida_jogo
        FOREIGN KEY (id_jogo) REFERENCES jogos(id_jogo),
    CONSTRAINT fk_partida_torneio
        FOREIGN KEY (id_torneio) REFERENCES torneios(id_torneio),
    CONSTRAINT chk_status_partida CHECK (
        status IN ('Agendada', 'Em andamento', 'Finalizada', 'Cancelada')
    )
);

CREATE TABLE historico_partidas (
    id_historico SERIAL PRIMARY KEY,
    id_partida INTEGER NOT NULL,
    id_jogador INTEGER NOT NULL,
    data_registro TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    descricao TEXT NOT NULL,
    CONSTRAINT fk_historico_partida
        FOREIGN KEY (id_partida) REFERENCES partidas(id_partida),
    CONSTRAINT fk_historico_jogador
        FOREIGN KEY (id_jogador) REFERENCES jogadores(id_jogador)
);

INSERT INTO jogadores (nickname, email, senha, ativo) VALUES
('ShadowBR', 'shadow@email.com', 'senha123', TRUE),
('NinjaPro', 'ninja@email.com', 'senha456', TRUE),
('DarkWolf', 'darkwolf@email.com', 'senha789', TRUE);

INSERT INTO jogos (nome, categoria, descricao) VALUES
('League of Legends', 'MOBA', 'Jogo competitivo de estratégia em equipe'),
('Counter-Strike 2', 'FPS', 'Jogo de tiro em primeira pessoa'),
('Valorant', 'FPS', 'Jogo de tiro tático');

INSERT INTO torneios (nome, data_inicio, data_fim, status) VALUES
('Copa Gamer 2026', '2026-12-01', '2026-12-10', 'Inscrições'),
('Arena E-sports', '2026-12-15', '2026-12-20', 'Inscrições'),
('Desafio Pro League', '2027-01-05', '2027-01-15', 'Inscrições');

CREATE OR REPLACE FUNCTION fn_validar_partida()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM jogadores
        WHERE id_jogador = NEW.id_jogador
          AND ativo = TRUE
    ) THEN
        RAISE EXCEPTION 'O jogador informado não existe ou está inativo.';
    END IF;

    NEW.data_criacao := CURRENT_TIMESTAMP;

    RETURN NEW;
END;
$$;

CREATE OR REPLACE FUNCTION fn_registrar_historico_partida()
RETURNS TRIGGER
LANGUAGE plpgsql
AS $$
BEGIN
    INSERT INTO historico_partidas (
        id_partida,
        id_jogador,
        descricao
    )
    VALUES (
        NEW.id_partida,
        NEW.id_jogador,
        'Partida cadastrada: ' || NEW.titulo
    );

    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_validar_partida
BEFORE INSERT ON partidas
FOR EACH ROW
EXECUTE FUNCTION fn_validar_partida();

CREATE TRIGGER trg_historico_partida
AFTER INSERT ON partidas
FOR EACH ROW
EXECUTE FUNCTION fn_registrar_historico_partida();

INSERT INTO partidas (
    titulo,
    id_jogador,
    id_jogo,
    id_torneio,
    data_agendamento,
    status
) VALUES
(
    'ShadowBR vs NinjaPro',
    1,
    1,
    1,
    '2026-12-02 14:00:00',
    'Agendada'
),
(
    'DarkWolf vs ShadowBR',
    3,
    2,
    2,
    '2026-12-16 16:00:00',
    'Agendada'
),
(
    'NinjaPro vs DarkWolf',
    2,
    3,
    3,
    '2027-01-06 18:00:00',
    'Agendada'
);

CREATE OR REPLACE FUNCTION fn_buscar_jogadores(
    p_termo TEXT
)
RETURNS TABLE (
    id_jogador INTEGER,
    nickname VARCHAR(50),
    email VARCHAR(100),
    ativo BOOLEAN
)
LANGUAGE plpgsql
AS $$
BEGIN
    RETURN QUERY
    SELECT
        j.id_jogador,
        j.nickname,
        j.email,
        j.ativo
    FROM jogadores j
    WHERE j.nickname ILIKE '%' || p_termo || '%'
       OR j.email ILIKE '%' || p_termo || '%';
END;
$$;

CREATE OR REPLACE VIEW vw_painel_principal AS
SELECT
    j.nickname,
    p.titulo AS titulo_partida,
    g.categoria,
    p.data_agendamento AS data_partida,
    p.status
FROM partidas p
INNER JOIN jogadores j
    ON p.id_jogador = j.id_jogador
INNER JOIN jogos g
    ON p.id_jogo = g.id_jogo;

CREATE OR REPLACE VIEW vw_cronograma_partidas AS
SELECT
    p.id_partida,
    p.titulo AS titulo_partida,
    p.data_agendamento,
    p.status,
    (p.data_agendamento::DATE - CURRENT_DATE) AS dias_restantes,
    j.nickname AS jogador_responsavel,
    g.nome AS jogo,
    t.nome AS torneio
FROM partidas p
INNER JOIN jogadores j
    ON p.id_jogador = j.id_jogador
INNER JOIN jogos g
    ON p.id_jogo = g.id_jogo
INNER JOIN torneios t
    ON p.id_torneio = t.id_torneio
ORDER BY p.data_agendamento ASC;

SELECT * FROM vw_painel_principal;
SELECT * FROM vw_cronograma_partidas;
SELECT * FROM fn_buscar_jogadores('Shadow');
SELECT * FROM historico_partidas;


UPDATE jogadores
SET ativo = FALSE
WHERE id_jogador = 1;

INSERT INTO partidas (
    titulo,
    id_jogador,
    id_jogo,
    id_torneio,
    data_agendamento
) VALUES (
    'Teste de validação',
    1,
    1,
    1,
    '2026-12-03 15:00:00'
);

UPDATE jogadores
SET ativo = TRUE
WHERE id_jogador = 1;

SELECT *
FROM vw_cronograma_partidas
ORDER BY data_agendamento ASC;