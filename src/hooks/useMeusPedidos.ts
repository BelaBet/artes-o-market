import { useQuery } from "@tanstack/react-query";
import { supabase } from "@/integrations/supabase/client";
import { useAuth } from "@/contexts/AuthContext";

export interface ItemDaCompra {
  title: string;
  quantity: number;
  totalCents: number;
}

export interface MinhaCompra {
  id: string;
  number: number;
  status: string;
  paymentMethod: string | null;
  totalCents: number;
  createdAt: string;
  items: ItemDaCompra[];
}

/** Histórico de compras de quem está logado — "Minhas Compras". */
export function useMeusPedidos() {
  const { user } = useAuth();

  const query = useQuery({
    queryKey: ["meus-pedidos", user?.id],
    enabled: !!user,
    queryFn: async (): Promise<MinhaCompra[]> => {
      const { data, error } = await supabase
        .from("orders")
        .select("id, number, status, payment_method, total_cents, created_at, order_items(title, quantity, total_cents)")
        .eq("buyer_user_id", user!.id)
        .order("created_at", { ascending: false });
      if (error) throw error;
      return (data ?? []).map((o) => ({
        id: o.id,
        number: o.number,
        status: o.status,
        paymentMethod: o.payment_method,
        totalCents: o.total_cents,
        createdAt: o.created_at,
        items: o.order_items ?? [],
      }));
    },
    staleTime: 15_000,
  });

  return { pedidos: query.data ?? [], loading: query.isLoading };
}

export interface ItemDoComprovante {
  title: string;
  quantity: number;
  unitPriceCents: number;
  totalCents: number;
  vendedor: string;
}

export interface Comprovante {
  id: string;
  number: number;
  status: string;
  paymentMethod: string | null;
  paidAt: string | null;
  canceledAt: string | null;
  subtotalCents: number;
  shippingCents: number;
  discountCents: number;
  totalCents: number;
  buyerName: string;
  buyerEmail: string;
  buyerDocument: string | null;
  items: ItemDoComprovante[];
}

/** Dados completos de um pedido pra montar o comprovante de pagamento. */
export function useComprovantePagamento(orderId: string | undefined) {
  const query = useQuery({
    queryKey: ["comprovante", orderId],
    enabled: !!orderId,
    queryFn: async (): Promise<Comprovante | null> => {
      const { data, error } = await supabase
        .from("orders")
        .select(
          `id, number, status, payment_method, paid_at, canceled_at,
           subtotal_cents, shipping_cents, discount_cents, total_cents,
           buyer_name, buyer_email, buyer_document,
           order_items(title, quantity, unit_price_cents, total_cents, artisans(shop_name, public_name))`,
        )
        .eq("id", orderId!)
        .maybeSingle();
      if (error) throw error;
      if (!data) return null;
      return {
        id: data.id,
        number: data.number,
        status: data.status,
        paymentMethod: data.payment_method,
        paidAt: data.paid_at,
        canceledAt: data.canceled_at,
        subtotalCents: data.subtotal_cents,
        shippingCents: data.shipping_cents,
        discountCents: data.discount_cents,
        totalCents: data.total_cents,
        buyerName: data.buyer_name,
        buyerEmail: data.buyer_email,
        buyerDocument: data.buyer_document,
        items: (data.order_items ?? []).map((i) => ({
          title: i.title,
          quantity: i.quantity,
          unitPriceCents: i.unit_price_cents,
          totalCents: i.total_cents,
          vendedor: i.artisans?.public_name || i.artisans?.shop_name || "Artesão",
        })),
      };
    },
    staleTime: 15_000,
  });

  return { comprovante: query.data ?? null, loading: query.isLoading };
}
