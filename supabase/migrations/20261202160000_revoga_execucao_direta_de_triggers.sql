-- As 7 funções abaixo são SECURITY DEFINER só porque disparam como
-- trigger (RETURNS trigger) e precisam rodar com privilégio pra fazer
-- a validação/efeito colateral (ex.: baixar estoque, criar perfil no
-- cadastro). O Postgres nunca deixa chamá-las direto fora de um
-- trigger ("trigger functions can only be called as triggers"), mas o
-- Postgres concede EXECUTE a PUBLIC por padrão em toda função nova, o
-- que faz o linter do Supabase (corretamente) apontar que anon/
-- authenticated conseguem "chamar" via /rest/v1/rpc/<nome> — mesmo que
-- a chamada sempre erre. Revogar fecha essa superfície de qualquer
-- jeito, sem efeito nenhum nos triggers (o Postgres não exige EXECUTE
-- do papel que disparou a trigger para ela rodar).
REVOKE EXECUTE ON FUNCTION public.artesao_so_responde() FROM PUBLIC;
REVOKE EXECUTE ON FUNCTION public.atualizar_ultima_mensagem() FROM PUBLIC;
REVOKE EXECUTE ON FUNCTION public.autor_nao_altera_resposta() FROM PUBLIC;
REVOKE EXECUTE ON FUNCTION public.baixar_estoque_no_pagamento() FROM PUBLIC;
REVOKE EXECUTE ON FUNCTION public.handle_new_user() FROM PUBLIC;
REVOKE EXECUTE ON FUNCTION public.mensagem_so_marca_lida() FROM PUBLIC;
REVOKE EXECUTE ON FUNCTION public.pedido_artesao_so_status() FROM PUBLIC;

-- Revogar de PUBLIC não bastou: o Supabase concede EXECUTE direto pros
-- papéis anon/authenticated (não só por herança de PUBLIC) em toda
-- função nova do schema public. Revoga explicitamente dos dois.
REVOKE EXECUTE ON FUNCTION public.artesao_so_responde() FROM anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.atualizar_ultima_mensagem() FROM anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.autor_nao_altera_resposta() FROM anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.baixar_estoque_no_pagamento() FROM anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.handle_new_user() FROM anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.mensagem_so_marca_lida() FROM anon, authenticated;
REVOKE EXECUTE ON FUNCTION public.pedido_artesao_so_status() FROM anon, authenticated;
