import { jsonOk, mapRpcError } from "../../_shared/envelope.ts";
import type { RpcContext } from "./types.ts";

/// Rol bazlı ayrı paneller için actor_uid tabanlı özet RPC handler'ları.
export async function handle_paneller(ctx: RpcContext): Promise<Response | null> {
  const { rpcAdi, adminClient, actorUid, origin } = ctx;

  switch (rpcAdi) {
    case "sakinPanelOzeti": {
      const { data, error } = await adminClient.rpc("app_sakin_panel_ozeti", {
        p_actor_uid: actorUid,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "avukatDosyalarimGetir": {
      const { data, error } = await adminClient.rpc("app_avukat_dosyalarim_getir", {
        p_actor_uid: actorUid,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "tedarikciIslerimGetir": {
      const { data, error } = await adminClient.rpc("app_tedarikci_islerim_getir", {
        p_actor_uid: actorUid,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "personelPanelOzeti": {
      const { data, error } = await adminClient.rpc("app_personel_panel_ozeti", {
        p_actor_uid: actorUid,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "denetciPanelOzeti": {
      const { data, error } = await adminClient.rpc("app_denetci_panel_ozeti", {
        p_actor_uid: actorUid,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "temsilciPanelOzeti": {
      const { data, error } = await adminClient.rpc("app_temsilci_panel_ozeti", {
        p_actor_uid: actorUid,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    case "arsivPanelOzeti": {
      const { data, error } = await adminClient.rpc("app_arsiv_panel_ozeti", {
        p_actor_uid: actorUid,
      });
      return error ? mapRpcError(error.message, origin) : jsonOk(data as Record<string, unknown>, origin);
    }

    default:
      return null;
  }
}
