import { useQuery } from "@tanstack/react-query";
import { supabase } from "@/integrations/supabase/client";

export interface TaxasDeServico {
  pixBps: number;
  cardBps: number;
  boletoCents: number;
  cardBpsPorParcela: Record<number, number>;
}

const PADRAO: TaxasDeServico = { pixBps: 0, cardBps: 0, boletoCents: 0, cardBpsPorParcela: {} };

/**
 * Taxas de serviço cobradas por forma de pagamento — vêm de
 * platform_settings e card_installment_fees, a mesma config que
 * private.taxa_de_servico() usa no banco pra calcular o total de
 * verdade do pedido. O checkout lê daqui pra mostrar, antes de
 * confirmar, exatamente o que vai ser cobrado (sem isso o resumo
 * mostrava só o subtotal, sem a taxa).
 */
export function usePlatformSettings() {
  const query = useQuery({
    queryKey: ["taxas-de-servico"],
    queryFn: async (): Promise<TaxasDeServico> => {
      const [configuracao, parcelas] = await Promise.all([
        supabase
          .from("platform_settings")
          .select("service_fee_pix_bps, service_fee_card_bps, service_fee_boleto_cents")
          .maybeSingle(),
        supabase.from("card_installment_fees").select("installments, fee_bps"),
      ]);
      if (configuracao.error) throw configuracao.error;
      if (parcelas.error) throw parcelas.error;
      if (!configuracao.data) return PADRAO;
      return {
        pixBps: configuracao.data.service_fee_pix_bps,
        cardBps: configuracao.data.service_fee_card_bps,
        boletoCents: configuracao.data.service_fee_boleto_cents,
        cardBpsPorParcela: Object.fromEntries(
          (parcelas.data ?? []).map((p) => [p.installments, p.fee_bps]),
        ),
      };
    },
    staleTime: 5 * 60_000,
  });

  return { taxas: query.data ?? PADRAO, loading: query.isLoading };
}

/** bps do cartão pra um número de parcelas, com fallback pra taxa fixa se faltar linha. */
function bpsDoCartao(installments: number, taxas: TaxasDeServico): number {
  return taxas.cardBpsPorParcela[Math.max(installments, 1)] ?? taxas.cardBps;
}

/** Mesma fórmula de private.taxa_de_servico() no banco — dividir por 10000 trunca igual ao INTEGER do Postgres. */
export function calcularTaxaDeServicoCents(
  metodo: "pix" | "credit_card" | "boleto",
  subtotalCents: number,
  taxas: TaxasDeServico,
  installments = 1,
): number {
  if (metodo === "boleto") return taxas.boletoCents;
  const bps = metodo === "pix" ? taxas.pixBps : bpsDoCartao(installments, taxas);
  return Math.floor((subtotalCents * bps) / 10000);
}

/** "399" (bps) → "3,99%" */
export function formatarPercentualBps(bps: number): string {
  return `${(bps / 100).toFixed(2).replace(".", ",")}%`;
}

/** Faixa de taxa do cartão (menor parcela a maior) pra exibir onde não dá pra mostrar uma por parcela. */
export function formatarFaixaPercentualCartao(taxas: TaxasDeServico): string {
  const valores = Object.values(taxas.cardBpsPorParcela);
  if (valores.length === 0) return formatarPercentualBps(taxas.cardBps);
  const min = Math.min(...valores);
  const max = Math.max(...valores);
  if (min === max) return formatarPercentualBps(min);
  return `${formatarPercentualBps(min)} a ${formatarPercentualBps(max)}`;
}
