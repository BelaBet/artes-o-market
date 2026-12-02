-- Consolida pares/trincas de políticas RLS permissivas que o Postgres
-- já avaliava com OR implícito pra mesma (role, ação) — cada caso abaixo
-- é reescrito pra ter exatamente 1 política permissiva por ação, com a
-- MESMA condição final de antes (só muda a forma de declarar, nunca o
-- que é permitido).

-- artisan_billing: 3 políticas cobriam SELECT (admin via ALL, admin via
-- SELECT dedicado, dono via SELECT). Funde os 2 SELECTs e separa o ALL
-- do admin em INSERT/UPDATE/DELETE (SELECT dele já fica coberto no
-- SELECT fundido).
DROP POLICY IF EXISTS "Somente admin lê dados financeiros" ON public.artisan_billing;
DROP POLICY IF EXISTS "Artesão vê o andamento do próprio cadastro" ON public.artisan_billing;
CREATE POLICY "Artesão ou admin vê os dados financeiros" ON public.artisan_billing
  FOR SELECT TO authenticated USING (owns_artisan(artisan_id) OR is_admin());

DROP POLICY IF EXISTS "Somente admin altera dados financeiros" ON public.artisan_billing;
CREATE POLICY "Somente admin insere dados financeiros" ON public.artisan_billing
  FOR INSERT TO authenticated WITH CHECK (is_admin());
CREATE POLICY "Somente admin atualiza dados financeiros" ON public.artisan_billing
  FOR UPDATE TO authenticated USING (is_admin()) WITH CHECK (is_admin());
CREATE POLICY "Somente admin apaga dados financeiros" ON public.artisan_billing
  FOR DELETE TO authenticated USING (is_admin());

-- artisan_materials / artisan_offerings / artisan_styles / artisan_techniques:
-- o SELECT "são públicos" (true) já cobre a visão do próprio dono, então
-- o ALL do dono fica só com INSERT/UPDATE/DELETE (a política SELECT
-- pública não muda).
DROP POLICY IF EXISTS "Artesão gerencia os próprios materiais" ON public.artisan_materials;
CREATE POLICY "Artesão insere os próprios materiais" ON public.artisan_materials
  FOR INSERT TO authenticated WITH CHECK (owns_artisan(artisan_id));
CREATE POLICY "Artesão atualiza os próprios materiais" ON public.artisan_materials
  FOR UPDATE TO authenticated USING (owns_artisan(artisan_id)) WITH CHECK (owns_artisan(artisan_id));
CREATE POLICY "Artesão remove os próprios materiais" ON public.artisan_materials
  FOR DELETE TO authenticated USING (owns_artisan(artisan_id));

DROP POLICY IF EXISTS "Artesão gerencia as próprias ofertas" ON public.artisan_offerings;
CREATE POLICY "Artesão insere as próprias ofertas" ON public.artisan_offerings
  FOR INSERT TO authenticated WITH CHECK (owns_artisan(artisan_id));
CREATE POLICY "Artesão atualiza as próprias ofertas" ON public.artisan_offerings
  FOR UPDATE TO authenticated USING (owns_artisan(artisan_id)) WITH CHECK (owns_artisan(artisan_id));
CREATE POLICY "Artesão remove as próprias ofertas" ON public.artisan_offerings
  FOR DELETE TO authenticated USING (owns_artisan(artisan_id));

DROP POLICY IF EXISTS "Artesão gerencia os próprios estilos" ON public.artisan_styles;
CREATE POLICY "Artesão insere os próprios estilos" ON public.artisan_styles
  FOR INSERT TO authenticated WITH CHECK (owns_artisan(artisan_id));
CREATE POLICY "Artesão atualiza os próprios estilos" ON public.artisan_styles
  FOR UPDATE TO authenticated USING (owns_artisan(artisan_id)) WITH CHECK (owns_artisan(artisan_id));
CREATE POLICY "Artesão remove os próprios estilos" ON public.artisan_styles
  FOR DELETE TO authenticated USING (owns_artisan(artisan_id));

DROP POLICY IF EXISTS "Artesão gerencia as próprias técnicas" ON public.artisan_techniques;
CREATE POLICY "Artesão insere as próprias técnicas" ON public.artisan_techniques
  FOR INSERT TO authenticated WITH CHECK (owns_artisan(artisan_id));
CREATE POLICY "Artesão atualiza as próprias técnicas" ON public.artisan_techniques
  FOR UPDATE TO authenticated USING (owns_artisan(artisan_id)) WITH CHECK (owns_artisan(artisan_id));
CREATE POLICY "Artesão remove as próprias técnicas" ON public.artisan_techniques
  FOR DELETE TO authenticated USING (owns_artisan(artisan_id));

-- categories: mesmo padrão (SELECT público true + ALL do admin).
DROP POLICY IF EXISTS "Só admin gerencia categorias" ON public.categories;
CREATE POLICY "Só admin insere categorias" ON public.categories
  FOR INSERT TO authenticated WITH CHECK (is_admin());
CREATE POLICY "Só admin atualiza categorias" ON public.categories
  FOR UPDATE TO authenticated USING (is_admin()) WITH CHECK (is_admin());
CREATE POLICY "Só admin apaga categorias" ON public.categories
  FOR DELETE TO authenticated USING (is_admin());

-- artisans: "admin edita qualquer loja" e "artesão edita a própria" são
-- condições diferentes que precisam continuar as duas — funde em 1
-- política com OR (resultado idêntico ao de 2 políticas permissivas).
DROP POLICY IF EXISTS "Admin edita qualquer loja" ON public.artisans;
DROP POLICY IF EXISTS "Artesão edita a própria loja" ON public.artisans;
CREATE POLICY "Admin ou artesão edita a loja" ON public.artisans
  FOR UPDATE TO authenticated
  USING (is_admin() OR (user_id = (select auth.uid())))
  WITH CHECK (is_admin() OR (user_id = (select auth.uid())));

-- custom_request_items: o SELECT "segue a encomenda" já inclui o caso
-- do comprador dono, então o ALL do comprador fica só com
-- INSERT/UPDATE/DELETE.
DROP POLICY IF EXISTS "Comprador gerencia os itens da própria encomenda" ON public.custom_request_items;
CREATE POLICY "Comprador insere itens da própria encomenda" ON public.custom_request_items
  FOR INSERT TO authenticated WITH CHECK (
    EXISTS (SELECT 1 FROM custom_requests r WHERE ((r.id = custom_request_items.request_id) AND (r.buyer_user_id = (select auth.uid()))))
  );
CREATE POLICY "Comprador atualiza itens da própria encomenda" ON public.custom_request_items
  FOR UPDATE TO authenticated
  USING (EXISTS (SELECT 1 FROM custom_requests r WHERE ((r.id = custom_request_items.request_id) AND (r.buyer_user_id = (select auth.uid())))))
  WITH CHECK (EXISTS (SELECT 1 FROM custom_requests r WHERE ((r.id = custom_request_items.request_id) AND (r.buyer_user_id = (select auth.uid())))));
CREATE POLICY "Comprador remove itens da própria encomenda" ON public.custom_request_items
  FOR DELETE TO authenticated USING (
    EXISTS (SELECT 1 FROM custom_requests r WHERE ((r.id = custom_request_items.request_id) AND (r.buyer_user_id = (select auth.uid()))))
  );

-- favorites: depois da otimização anterior as 2 políticas (ALL e
-- SELECT) ficaram com a MESMA condição — a de SELECT é só redundante.
DROP POLICY IF EXISTS "Cada um enxerga os próprios favoritos" ON public.favorites;

-- orders: mesmo padrão do artisans (admin + artesão com condições
-- diferentes, funde com OR).
DROP POLICY IF EXISTS "Admin atualiza qualquer pedido" ON public.orders;
DROP POLICY IF EXISTS "Artesão atualiza pedido em que tem item" ON public.orders;
CREATE POLICY "Admin ou artesão atualiza o pedido" ON public.orders
  FOR UPDATE TO authenticated
  USING (is_admin() OR pedido_tem_item_meu(id))
  WITH CHECK (is_admin() OR pedido_tem_item_meu(id));

-- product_images: o SELECT "segue a visibilidade do produto" já inclui
-- o caso do dono (owns_artisan), então o ALL do dono fica só com
-- INSERT/UPDATE/DELETE.
DROP POLICY IF EXISTS "Artesão gerencia as imagens dos próprios produtos" ON public.product_images;
CREATE POLICY "Artesão insere imagens dos próprios produtos" ON public.product_images
  FOR INSERT TO authenticated WITH CHECK (
    EXISTS (SELECT 1 FROM products p WHERE ((p.id = product_images.product_id) AND owns_artisan(p.artisan_id)))
  );
CREATE POLICY "Artesão atualiza imagens dos próprios produtos" ON public.product_images
  FOR UPDATE TO authenticated
  USING (EXISTS (SELECT 1 FROM products p WHERE ((p.id = product_images.product_id) AND owns_artisan(p.artisan_id))))
  WITH CHECK (EXISTS (SELECT 1 FROM products p WHERE ((p.id = product_images.product_id) AND owns_artisan(p.artisan_id))));
CREATE POLICY "Artesão remove imagens dos próprios produtos" ON public.product_images
  FOR DELETE TO authenticated USING (
    EXISTS (SELECT 1 FROM products p WHERE ((p.id = product_images.product_id) AND owns_artisan(p.artisan_id)))
  );

-- reviews: artesão (só pode responder) e autor (edita a própria) são
-- condições diferentes que precisam continuar as duas — funde em 1
-- política com OR, preservando a restrição extra de cada lado.
DROP POLICY IF EXISTS "Artesão responde avaliação da própria loja" ON public.reviews;
DROP POLICY IF EXISTS "Autor edita a própria avaliação" ON public.reviews;
CREATE POLICY "Artesão responde ou autor edita a avaliação" ON public.reviews
  FOR UPDATE TO authenticated
  USING (owns_artisan(artisan_id) OR (author_id = (select auth.uid())))
  WITH CHECK (
    (owns_artisan(artisan_id) AND avaliacao_apenas_resposta(id, rating, comment, author_id, order_item_id, artisan_id, product_id, experience_id))
    OR (author_id = (select auth.uid()))
  );
