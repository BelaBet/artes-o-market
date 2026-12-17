-- Taxa do cartão varia por número de parcelas (tabela real do Pagar.me
-- pra esta conta), não é mais uma taxa fixa — substitui o uso isolado
-- de platform_settings.service_fee_card_bps pra pagamento por cartão.
CREATE TABLE IF NOT EXISTS public.card_installment_fees (
  installments smallint PRIMARY KEY CHECK (installments BETWEEN 1 AND 12),
  fee_bps integer NOT NULL CHECK (fee_bps >= 0)
);

INSERT INTO public.card_installment_fees (installments, fee_bps) VALUES
  (1, 554), (2, 797), (3, 894), (4, 990), (5, 1087), (6, 1183),
  (7, 1312), (8, 1408), (9, 1504), (10, 1600), (11, 1697), (12, 1793)
ON CONFLICT (installments) DO UPDATE SET fee_bps = EXCLUDED.fee_bps;

ALTER TABLE public.card_installment_fees ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Taxas de parcelamento são públicas" ON public.card_installment_fees;
CREATE POLICY "Taxas de parcelamento são públicas" ON public.card_installment_fees
  FOR SELECT TO public USING (true);

DROP POLICY IF EXISTS "Só admin altera taxas de parcelamento" ON public.card_installment_fees;
CREATE POLICY "Só admin altera taxas de parcelamento" ON public.card_installment_fees
  FOR ALL TO authenticated USING (is_admin()) WITH CHECK (is_admin());

-- private.taxa_de_servico passa a receber o número de parcelas e
-- consultar a tabela acima pra cartão; mantém service_fee_card_bps
-- como fallback só se faltar linha pra aquele número de parcelas.
CREATE OR REPLACE FUNCTION private.taxa_de_servico(_subtotal_cents integer, _metodo payment_method, _installments integer DEFAULT 1)
RETURNS integer LANGUAGE sql STABLE SECURITY DEFINER SET search_path TO 'public'
AS $function$
  SELECT CASE _metodo
    WHEN 'pix'         THEN (_subtotal_cents * (SELECT service_fee_pix_bps FROM public.platform_settings WHERE id)) / 10000
    WHEN 'credit_card' THEN (_subtotal_cents * COALESCE(
                               (SELECT fee_bps FROM public.card_installment_fees WHERE installments = GREATEST(_installments, 1)),
                               (SELECT service_fee_card_bps FROM public.platform_settings WHERE id)
                             )) / 10000
    WHEN 'boleto'      THEN (SELECT service_fee_boleto_cents FROM public.platform_settings WHERE id)
  END;
$function$;

-- definir_pagamento já recebia _installments — só faltava repassar pra taxa_de_servico.
CREATE OR REPLACE FUNCTION private.definir_pagamento(_order_id uuid, _metodo payment_method, _installments integer DEFAULT 1)
RETURNS orders LANGUAGE plpgsql SECURITY DEFINER SET search_path TO 'public'
AS $function$
DECLARE _pedido public.orders; _taxa INTEGER;
BEGIN
  SELECT * INTO _pedido FROM public.orders WHERE id = _order_id AND buyer_user_id = auth.uid() FOR UPDATE;
  IF NOT FOUND THEN RAISE EXCEPTION 'Pedido não encontrado'; END IF;
  IF _pedido.status <> 'pending' THEN RAISE EXCEPTION 'Este pedido já foi processado'; END IF;
  _taxa := private.taxa_de_servico(_pedido.subtotal_cents, _metodo, GREATEST(_installments, 1));
  UPDATE public.orders
  SET payment_method = _metodo,
      installments = CASE WHEN _metodo = 'credit_card' THEN GREATEST(_installments, 1) ELSE 1 END,
      service_fee_cents = _taxa,
      total_cents = _pedido.subtotal_cents + _pedido.shipping_cents - _pedido.discount_cents + _taxa
  WHERE id = _order_id RETURNING * INTO _pedido;
  RETURN _pedido;
END;
$function$;

-- O CREATE OR REPLACE acima criou uma SOBRECARGA nova de private.taxa_de_servico
-- (3 parâmetros), deixando a versão antiga de 2 parâmetros (taxa fixa de cartão)
-- ainda existindo. A fachada public.taxa_de_servico (só 2 parâmetros) resolvia pra
-- essa versão antiga e ficou desatualizada. Remove a sobrecarga antiga e recria a
-- fachada já recebendo parcelas, igual private.definir_pagamento já faz.
DROP FUNCTION IF EXISTS private.taxa_de_servico(integer, payment_method);
DROP FUNCTION IF EXISTS public.taxa_de_servico(integer, payment_method);

CREATE FUNCTION public.taxa_de_servico(_subtotal_cents integer, _metodo payment_method, _installments integer DEFAULT 1)
RETURNS integer LANGUAGE sql STABLE SECURITY INVOKER SET search_path TO 'public'
AS $function$
  SELECT private.taxa_de_servico(_subtotal_cents, _metodo, _installments);
$function$;

REVOKE ALL ON FUNCTION public.taxa_de_servico(integer, payment_method, integer) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.taxa_de_servico(integer, payment_method, integer) TO anon, authenticated, service_role;
