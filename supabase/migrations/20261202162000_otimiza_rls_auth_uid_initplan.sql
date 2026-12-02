-- Troca auth.uid() por (select auth.uid()) nas políticas de RLS
-- apontadas pelo linter de performance do Supabase. Isso faz o
-- Postgres avaliar a função uma vez por consulta (via InitPlan) em vez
-- de uma vez por linha — mesma lógica, mais rápido em escala. Nenhuma
-- condição muda, só a forma de avaliar auth.uid().

-- profiles
DROP POLICY IF EXISTS "Users can insert their own profile" ON public.profiles;
CREATE POLICY "Users can insert their own profile" ON public.profiles
  FOR INSERT TO authenticated WITH CHECK ((select auth.uid()) = user_id);

DROP POLICY IF EXISTS "Cada um vê o próprio perfil" ON public.profiles;
CREATE POLICY "Cada um vê o próprio perfil" ON public.profiles
  FOR SELECT TO authenticated USING (((select auth.uid()) = user_id) OR is_admin());

DROP POLICY IF EXISTS "Users can update their own profile" ON public.profiles;
CREATE POLICY "Users can update their own profile" ON public.profiles
  FOR UPDATE TO authenticated USING ((select auth.uid()) = user_id) WITH CHECK ((select auth.uid()) = user_id);

-- user_roles
DROP POLICY IF EXISTS "Cada um vê os próprios papéis" ON public.user_roles;
CREATE POLICY "Cada um vê os próprios papéis" ON public.user_roles
  FOR SELECT TO authenticated USING (((select auth.uid()) = user_id) OR is_admin());

-- artisans
DROP POLICY IF EXISTS "Lojas ativas são públicas" ON public.artisans;
CREATE POLICY "Lojas ativas são públicas" ON public.artisans
  FOR SELECT TO public USING ((status = 'active'::text) OR (user_id = (select auth.uid())) OR is_admin());

DROP POLICY IF EXISTS "Artesão edita a própria loja" ON public.artisans;
CREATE POLICY "Artesão edita a própria loja" ON public.artisans
  FOR UPDATE TO authenticated USING (user_id = (select auth.uid())) WITH CHECK (user_id = (select auth.uid()));

-- orders
DROP POLICY IF EXISTS "Comprador e artesão envolvido veem o pedido" ON public.orders;
CREATE POLICY "Comprador e artesão envolvido veem o pedido" ON public.orders
  FOR SELECT TO authenticated USING ((buyer_user_id = (select auth.uid())) OR pedido_tem_item_meu(id) OR is_admin());

DROP POLICY IF EXISTS "Comprador cria o próprio pedido" ON public.orders;
CREATE POLICY "Comprador cria o próprio pedido" ON public.orders
  FOR INSERT TO authenticated WITH CHECK ((buyer_user_id = (select auth.uid())) AND (status = 'pending'::order_status));

-- order_items
DROP POLICY IF EXISTS "Itens seguem a visibilidade do pedido" ON public.order_items;
CREATE POLICY "Itens seguem a visibilidade do pedido" ON public.order_items
  FOR SELECT TO authenticated USING (
    (EXISTS (SELECT 1 FROM orders o WHERE ((o.id = order_items.order_id) AND (o.buyer_user_id = (select auth.uid())))))
    OR owns_artisan(artisan_id) OR is_admin()
  );

-- favorites
DROP POLICY IF EXISTS "Cada um enxerga os próprios favoritos" ON public.favorites;
CREATE POLICY "Cada um enxerga os próprios favoritos" ON public.favorites
  FOR SELECT TO authenticated USING (user_id = (select auth.uid()));

DROP POLICY IF EXISTS "Cada um gerencia os próprios favoritos" ON public.favorites;
CREATE POLICY "Cada um gerencia os próprios favoritos" ON public.favorites
  FOR ALL TO authenticated USING (user_id = (select auth.uid())) WITH CHECK (user_id = (select auth.uid()));

-- conversations
DROP POLICY IF EXISTS "Comprador abre conversa" ON public.conversations;
CREATE POLICY "Comprador abre conversa" ON public.conversations
  FOR INSERT TO authenticated WITH CHECK (buyer_user_id = (select auth.uid()));

DROP POLICY IF EXISTS "Participantes veem a conversa" ON public.conversations;
CREATE POLICY "Participantes veem a conversa" ON public.conversations
  FOR SELECT TO authenticated USING ((buyer_user_id = (select auth.uid())) OR owns_artisan(artisan_id));

-- messages
DROP POLICY IF EXISTS "Participantes enviam mensagem" ON public.messages;
CREATE POLICY "Participantes enviam mensagem" ON public.messages
  FOR INSERT TO authenticated WITH CHECK ((sender_id = (select auth.uid())) AND participa_da_conversa(conversation_id));

-- custom_requests
DROP POLICY IF EXISTS "Comprador vê as próprias encomendas" ON public.custom_requests;
CREATE POLICY "Comprador vê as próprias encomendas" ON public.custom_requests
  FOR SELECT TO authenticated USING (
    (buyer_user_id = (select auth.uid()))
    OR ((status <> 'rascunho'::request_status) AND encomenda_e_minha(id))
    OR is_admin()
  );

DROP POLICY IF EXISTS "Comprador cria a própria encomenda" ON public.custom_requests;
CREATE POLICY "Comprador cria a própria encomenda" ON public.custom_requests
  FOR INSERT TO authenticated WITH CHECK ((buyer_user_id = (select auth.uid())) AND (status = 'rascunho'::request_status));

DROP POLICY IF EXISTS "Comprador edita a própria encomenda" ON public.custom_requests;
CREATE POLICY "Comprador edita a própria encomenda" ON public.custom_requests
  FOR UPDATE TO authenticated USING (buyer_user_id = (select auth.uid())) WITH CHECK (buyer_user_id = (select auth.uid()));

DROP POLICY IF EXISTS "Comprador apaga o próprio rascunho" ON public.custom_requests;
CREATE POLICY "Comprador apaga o próprio rascunho" ON public.custom_requests
  FOR DELETE TO authenticated USING ((buyer_user_id = (select auth.uid())) AND (status = 'rascunho'::request_status));

-- reviews
DROP POLICY IF EXISTS "Autor apaga a própria avaliação" ON public.reviews;
CREATE POLICY "Autor apaga a própria avaliação" ON public.reviews
  FOR DELETE TO authenticated USING ((author_id = (select auth.uid())) OR is_admin());

DROP POLICY IF EXISTS "Só quem comprou e recebeu avalia" ON public.reviews;
CREATE POLICY "Só quem comprou e recebeu avalia" ON public.reviews
  FOR INSERT TO authenticated WITH CHECK ((author_id = (select auth.uid())) AND pode_avaliar(order_item_id));

DROP POLICY IF EXISTS "Autor edita a própria avaliação" ON public.reviews;
CREATE POLICY "Autor edita a própria avaliação" ON public.reviews
  FOR UPDATE TO authenticated USING (author_id = (select auth.uid())) WITH CHECK (author_id = (select auth.uid()));

-- custom_request_items
DROP POLICY IF EXISTS "Itens seguem a encomenda" ON public.custom_request_items;
CREATE POLICY "Itens seguem a encomenda" ON public.custom_request_items
  FOR SELECT TO authenticated USING (
    EXISTS (SELECT 1 FROM custom_requests r WHERE ((r.id = custom_request_items.request_id)
      AND ((r.buyer_user_id = (select auth.uid())) OR encomenda_e_minha(r.id) OR is_admin())))
  );

DROP POLICY IF EXISTS "Comprador gerencia os itens da própria encomenda" ON public.custom_request_items;
CREATE POLICY "Comprador gerencia os itens da própria encomenda" ON public.custom_request_items
  FOR ALL TO authenticated USING (
    EXISTS (SELECT 1 FROM custom_requests r WHERE ((r.id = custom_request_items.request_id) AND (r.buyer_user_id = (select auth.uid()))))
  ) WITH CHECK (
    EXISTS (SELECT 1 FROM custom_requests r WHERE ((r.id = custom_request_items.request_id) AND (r.buyer_user_id = (select auth.uid()))))
  );

-- custom_request_attachments
DROP POLICY IF EXISTS "Anexos seguem a encomenda" ON public.custom_request_attachments;
CREATE POLICY "Anexos seguem a encomenda" ON public.custom_request_attachments
  FOR SELECT TO authenticated USING (
    EXISTS (SELECT 1 FROM custom_requests r WHERE ((r.id = custom_request_attachments.request_id)
      AND ((r.buyer_user_id = (select auth.uid())) OR encomenda_e_minha(r.id) OR is_admin())))
  );

DROP POLICY IF EXISTS "Participantes enviam anexo" ON public.custom_request_attachments;
CREATE POLICY "Participantes enviam anexo" ON public.custom_request_attachments
  FOR INSERT TO authenticated WITH CHECK (
    (uploaded_by = (select auth.uid()))
    AND (EXISTS (SELECT 1 FROM custom_requests r WHERE ((r.id = custom_request_attachments.request_id)
      AND ((r.buyer_user_id = (select auth.uid())) OR encomenda_e_minha(r.id)))))
  );

DROP POLICY IF EXISTS "Quem enviou pode remover o próprio anexo" ON public.custom_request_attachments;
CREATE POLICY "Quem enviou pode remover o próprio anexo" ON public.custom_request_attachments
  FOR DELETE TO authenticated USING (uploaded_by = (select auth.uid()));

-- custom_request_matches
DROP POLICY IF EXISTS "Artesão e comprador veem a distribuição" ON public.custom_request_matches;
CREATE POLICY "Artesão e comprador veem a distribuição" ON public.custom_request_matches
  FOR SELECT TO authenticated USING (
    owns_artisan(artisan_id)
    OR (EXISTS (SELECT 1 FROM custom_requests r WHERE ((r.id = custom_request_matches.request_id) AND (r.buyer_user_id = (select auth.uid())))))
    OR is_admin()
  );

-- reviews_legacy
DROP POLICY IF EXISTS "Authenticated users can insert reviews" ON public.reviews_legacy;
CREATE POLICY "Authenticated users can insert reviews" ON public.reviews_legacy
  FOR INSERT TO authenticated WITH CHECK (((select auth.uid()) IS NOT NULL) AND (artisan_user_id <> (select auth.uid())));

DROP POLICY IF EXISTS "Artisans can delete reviews on their profile" ON public.reviews_legacy;
CREATE POLICY "Artisans can delete reviews on their profile" ON public.reviews_legacy
  FOR DELETE TO authenticated USING ((select auth.uid()) = artisan_user_id);
