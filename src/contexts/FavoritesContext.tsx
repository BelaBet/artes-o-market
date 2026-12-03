import { createContext, useContext, useEffect, useRef, useState, ReactNode } from "react";
import { useAuth } from "@/contexts/AuthContext";
import { FAVORITOS_STORAGE_KEY } from "@/lib/storageKeys";

interface FavoritesContextType {
  favoritos: string[];
  isFavorito: (id: string) => boolean;
  alternarFavorito: (id: string) => void;
}

const FavoritesContext = createContext<FavoritesContextType | undefined>(undefined);

function carregarFavoritos(): string[] {
  try {
    const bruto = localStorage.getItem(FAVORITOS_STORAGE_KEY);
    if (!bruto) return [];
    const dados = JSON.parse(bruto);
    return Array.isArray(dados) ? dados.filter((x): x is string => typeof x === "string") : [];
  } catch {
    return [];
  }
}

/**
 * Busca os favoritos já salvos na conta e migra pra lá os que só
 * existiam no navegador. Importa o cliente Supabase sob demanda — o
 * FavoritesProvider carrega sempre, mas só entra aqui quando há conta
 * logada (e nos testes, nunca).
 */
async function sincronizarComServidor(userId: string, locaisAtuais: string[]): Promise<string[]> {
  const { supabase } = await import("@/integrations/supabase/client");
  const { data } = await supabase.from("favorites").select("product_id").eq("user_id", userId);
  const doServidor = new Set((data ?? []).map((f) => f.product_id));
  const paraMigrar = locaisAtuais.filter((id) => !doServidor.has(id));
  if (paraMigrar.length > 0) {
    await supabase
      .from("favorites")
      .upsert(
        paraMigrar.map((product_id) => ({ user_id: userId, product_id })),
        { onConflict: "user_id,product_id", ignoreDuplicates: true },
      );
  }
  return [...doServidor, ...paraMigrar];
}

/**
 * Favoritos (coração no card do produto).
 *
 * Sem conta: só no navegador (localStorage), igual o carrinho. Com
 * conta: sincroniza com a tabela `favorites` do banco, pra funcionar
 * em qualquer dispositivo — ao logar pela primeira vez num navegador,
 * os favoritos que a pessoa já tinha marcado como visitante são
 * migrados pra conta.
 */
export function FavoritesProvider({ children }: { children: ReactNode }) {
  const { user } = useAuth();
  const [favoritos, setFavoritos] = useState<string[]>(carregarFavoritos);
  const favoritosRef = useRef(favoritos);
  const contaSincronizadaRef = useRef<string | null>(null);

  useEffect(() => {
    favoritosRef.current = favoritos;
    try {
      localStorage.setItem(FAVORITOS_STORAGE_KEY, JSON.stringify(favoritos));
    } catch {
      // localStorage indisponível (modo privado, cota cheia) — segue em memória.
    }
  }, [favoritos]);

  useEffect(() => {
    if (!user) {
      // Ao deslogar, limpa — senão a próxima pessoa a usar o mesmo
      // navegador (visitante ou outra conta) veria os favoritos de
      // quem saiu, e um login futuro os "migraria" pra conta errada.
      if (contaSincronizadaRef.current !== null) {
        contaSincronizadaRef.current = null;
        setFavoritos([]);
      }
      return;
    }
    if (contaSincronizadaRef.current === user.id) return;
    contaSincronizadaRef.current = user.id;

    sincronizarComServidor(user.id, favoritosRef.current)
      .then(setFavoritos)
      .catch(() => {
        // Falha de rede: segue com o que já tinha localmente, sem travar a página.
      });
  }, [user]);

  const isFavorito = (id: string) => favoritos.includes(id);

  const alternarFavorito = (id: string) => {
    const estavaFavoritado = favoritos.includes(id);
    setFavoritos((prev) => (estavaFavoritado ? prev.filter((f) => f !== id) : [...prev, id]));
    if (!user) return;

    import("@/integrations/supabase/client").then(({ supabase }) => {
      if (estavaFavoritado) {
        supabase
          .from("favorites")
          .delete()
          .eq("user_id", user.id)
          .eq("product_id", id)
          .then(({ error }) => {
            if (error) setFavoritos((prev) => [...prev, id]);
          });
      } else {
        supabase
          .from("favorites")
          .upsert({ user_id: user.id, product_id: id }, { onConflict: "user_id,product_id" })
          .then(({ error }) => {
            if (error) setFavoritos((prev) => prev.filter((f) => f !== id));
          });
      }
    });
  };

  return (
    <FavoritesContext.Provider value={{ favoritos, isFavorito, alternarFavorito }}>
      {children}
    </FavoritesContext.Provider>
  );
}

export function useFavorites() {
  const ctx = useContext(FavoritesContext);
  if (!ctx) throw new Error("useFavorites must be used within FavoritesProvider");
  return ctx;
}
