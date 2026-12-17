import { Link, useParams } from "react-router-dom";
import { useComprovantePagamento } from "@/hooks/useMeusPedidos";
import { formatPriceCents } from "@/lib/data";
import { usePageMeta } from "@/hooks/usePageMeta";

const METODO_LABEL: Record<string, string> = {
  pix: "Pix",
  credit_card: "Cartão de crédito",
  boleto: "Boleto bancário",
};

function formatarData(iso: string): string {
  return new Date(iso).toLocaleString("pt-BR", {
    day: "2-digit",
    month: "2-digit",
    year: "numeric",
    hour: "2-digit",
    minute: "2-digit",
  });
}

const PaymentReceiptPage = () => {
  const { id } = useParams<{ id: string }>();
  usePageMeta("Comprovante de pagamento");
  const { comprovante, loading } = useComprovantePagamento(id);

  if (loading) {
    return <div className="min-h-screen flex items-center justify-center text-[0.82rem] text-muted-foreground">Carregando…</div>;
  }

  if (!comprovante) {
    return (
      <div className="min-h-screen flex items-center justify-center px-4">
        <div className="text-center">
          <div className="font-display text-[1.3rem] mb-2">Pedido não encontrado</div>
          <Link to="/minhas-compras" className="text-terra underline text-[0.82rem]">
            Voltar pra Minhas Compras
          </Link>
        </div>
      </div>
    );
  }

  if (!comprovante.paidAt) {
    return (
      <div className="min-h-screen flex items-center justify-center px-4">
        <div className="text-center max-w-[380px]">
          <div className="font-display text-[1.3rem] mb-2">Este pedido ainda não foi pago</div>
          <p className="text-[0.82rem] text-muted-foreground mb-4">
            O comprovante só fica disponível depois que o pagamento é confirmado.
          </p>
          <Link to={`/pedido/${comprovante.id}`} className="text-terra underline text-[0.82rem]">
            Ver o pedido
          </Link>
        </div>
      </div>
    );
  }

  return (
    <div className="min-h-screen bg-background">
      <div className="max-w-[560px] mx-auto px-4 py-8 print:py-0">
        <div className="flex items-center justify-between mb-8 print:hidden">
          <Link to={`/pedido/${comprovante.id}`} className="text-[0.74rem] text-muted-foreground hover:text-foreground">
            ← Voltar ao pedido
          </Link>
          <button
            onClick={() => window.print()}
            className="bg-espresso text-parchment px-5 py-2 font-body text-[0.68rem] tracking-[0.14em] uppercase hover:brightness-125 transition-all"
          >
            Baixar / Imprimir
          </button>
        </div>

        <div className="border border-border p-6 sm:p-8">
          <div className="flex items-center justify-between mb-6 pb-4 border-b border-border">
            <div>
              <div className="font-display font-semibold text-[1.3rem]">
                Feito <em className="italic text-terra">à Mão</em>
              </div>
              <div className="text-[0.62rem] tracking-[0.14em] uppercase text-muted-foreground mt-1">
                Comprovante de pagamento
              </div>
            </div>
            {comprovante.status === "refunded" && (
              <div className="border border-destructive text-destructive text-[0.6rem] tracking-[0.1em] uppercase font-semibold px-2.5 py-1">
                Estornado
              </div>
            )}
          </div>

          <div className="grid grid-cols-2 gap-4 mb-6 text-[0.8rem]">
            <div>
              <div className="text-[0.58rem] tracking-[0.12em] uppercase text-muted-foreground mb-1">Pedido</div>
              <div className="font-times">#{comprovante.number}</div>
            </div>
            <div>
              <div className="text-[0.58rem] tracking-[0.12em] uppercase text-muted-foreground mb-1">Pago em</div>
              <div>{formatarData(comprovante.paidAt)}</div>
            </div>
            <div>
              <div className="text-[0.58rem] tracking-[0.12em] uppercase text-muted-foreground mb-1">Forma de pagamento</div>
              <div>{(comprovante.paymentMethod && METODO_LABEL[comprovante.paymentMethod]) || "—"}</div>
            </div>
            <div>
              <div className="text-[0.58rem] tracking-[0.12em] uppercase text-muted-foreground mb-1">Comprador</div>
              <div>{comprovante.buyerName}</div>
            </div>
            <div className="col-span-2">
              <div className="text-[0.58rem] tracking-[0.12em] uppercase text-muted-foreground mb-1">E-mail</div>
              <div>{comprovante.buyerEmail}</div>
            </div>
            {comprovante.buyerDocument && (
              <div>
                <div className="text-[0.58rem] tracking-[0.12em] uppercase text-muted-foreground mb-1">CPF/CNPJ</div>
                <div className="font-times">{comprovante.buyerDocument}</div>
              </div>
            )}
          </div>

          <div className="border-t border-border pt-4 mb-4">
            <div className="text-[0.58rem] tracking-[0.12em] uppercase text-muted-foreground mb-3">Itens</div>
            <div className="space-y-2">
              {comprovante.items.map((item, i) => (
                <div key={i} className="flex items-start justify-between text-[0.8rem] gap-3">
                  <div className="min-w-0">
                    <div className="truncate">
                      {item.title} <span className="font-times text-muted-foreground">× {item.quantity}</span>
                    </div>
                    <div className="text-[0.64rem] text-muted-foreground">por {item.vendedor}</div>
                  </div>
                  <span className="font-times shrink-0">{formatPriceCents(item.totalCents)}</span>
                </div>
              ))}
            </div>
          </div>

          <div className="border-t border-border pt-4 space-y-1.5 text-[0.78rem]">
            <div className="flex justify-between text-muted-foreground">
              <span>Subtotal</span>
              <span className="font-times">{formatPriceCents(comprovante.subtotalCents)}</span>
            </div>
            {comprovante.shippingCents > 0 && (
              <div className="flex justify-between text-muted-foreground">
                <span>Frete</span>
                <span className="font-times">{formatPriceCents(comprovante.shippingCents)}</span>
              </div>
            )}
            {comprovante.discountCents > 0 && (
              <div className="flex justify-between text-muted-foreground">
                <span>Desconto</span>
                <span className="font-times">−{formatPriceCents(comprovante.discountCents)}</span>
              </div>
            )}
            <div className="flex justify-between font-display text-[1.05rem] pt-2 border-t border-border mt-2">
              <span>Total pago</span>
              <span className="font-times">{formatPriceCents(comprovante.totalCents)}</span>
            </div>
          </div>
        </div>

        <p className="text-[0.64rem] text-muted-foreground text-center mt-5 print:mt-3">
          Este comprovante confirma o pagamento processado pela plataforma Feito à Mão. Pedido #{comprovante.number}.
        </p>
      </div>
    </div>
  );
};

export default PaymentReceiptPage;
