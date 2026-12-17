import { useQuery } from "@tanstack/react-query";
import { supabase } from "@/integrations/supabase/client";

export interface TaxasDeServico {
  pixBps: number;
  cardBps: number;
  boletoCents: number;
}

const PADRAO: TaxasDeServico = { pixBps: 0, cardBps: 0, boletoCents: 0 };

/**
 * Taxas de serviço cobradas por forma de pagamento — vêm de
 * platform_settings, a mesma config que private.taxa_de_servico() usa
 * no banco pra calcular o total de verdade do pedido. O checkout lê
 * daqui pra mostrar, antes de confirmar, exatamente o que vai ser
 * cobrado (sem isso o resumo mostrava só o subtotal, sem a taxa).
 */
export function usePlatformSettings() {
  const query = useQuery({
    queryKey: ["taxas-de-servico"],
    queryFn: async (): Promise<TaxasDeServico> => {
      const { data, error } = await supabase
        .from("platform_settings")
        .select("service_fee_pix_bps, service_fee_card_bps, service_fee_boleto_cents")
        .maybeSingle();
      if (error) throw error;
      if (!data) return PADRAO;
      return {
        pixBps: data.service_fee_pix_bps,
        cardBps: data.service_fee_card_bps,
        boletoCents: data.service_fee_boleto_cents,
      };
    },
    staleTime: 5 * 60_000,
  });

  return { taxas: query.data ?? PADRAO, loading: query.isLoading };
}

/** Mesma fórmula de private.taxa_de_servico() no banco — dividir por 10000 trunca igual ao INTEGER do Postgres. */
export function calcularTaxaDeServicoCents(
  metodo: "pix" | "credit_card" | "boleto",
  subtotalCents: number,
  taxas: TaxasDeServico,
): number {
  if (metodo === "boleto") return taxas.boletoCents;
  const bps = metodo === "pix" ? taxas.pixBps : taxas.cardBps;
  return Math.floor((subtotalCents * bps) / 10000);
}

/** "399" (bps) → "3,99%" */
export function formatarPercentualBps(bps: number): string {
  return `${(bps / 100).toFixed(2).replace(".", ",")}%`;
}
