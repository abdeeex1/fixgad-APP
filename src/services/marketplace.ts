import { supabase } from './supabase';

export type IntegrationStatus =
  | { state: 'ready'; detail?: string }
  | { state: 'unavailable'; detail: string };

export type HrayfiApplicationState =
  | 'none'
  | 'pending'
  | 'under_review'
  | 'approved'
  | 'rejected';

export type ServiceCategory =
  {
    id: string;
    slug: string;
    nameEn: string;
    nameFr: string;
    nameAr: string;
  };

export type ServiceTrade = {
  id: string;
  slug: string;
  nameEn: string;
  nameFr: string;
  nameAr: string;
};

export type ServiceCatalogCategory = ServiceCategory & {
  trades: ServiceTrade[];
};

export type ServiceRequestDraft = {
  categoryId: string | null;
  tradeId: string | null;
  title: string;
  description: string;
  urgency: 'normal' | 'urgent';
  photoUris: string[];
  latitude: number | null;
  longitude: number | null;
  addressText: string | null;
  radiusMeters: 2000 | 5000 | 10000;
};

export type ServiceRequestSummary = {
  id: string;
  title: string;
  description: string;
  status: string;
  createdAt: string;
};

export type MarketplaceIntegration = {
  catalog: {
    list(): Promise<{
      status: IntegrationStatus;
      categories: ServiceCatalogCategory[];
    }>;
  };
  requests: {
    create(draft: ServiceRequestDraft): Promise<IntegrationStatus>;
    list(): Promise<{ status: IntegrationStatus; items: ServiceRequestSummary[] }>;
  };
  hrayfiApplication: {
    getStatus(): Promise<{
      status: IntegrationStatus;
      application: HrayfiApplicationState;
    }>;
  };
};

// This boundary intentionally exposes no fake data or successful mutations.
// Implement these methods against approved backend contracts in Phase 2.1.
export const marketplace: MarketplaceIntegration = {
  catalog: {
    async list() {
      if (!supabase) {
        return {
          status: {
            state: 'unavailable' as const,
            detail: 'Supabase is not configured.',
          },
          categories: [],
        };
      }

      const [categoriesResult, tradesResult, linksResult] = await Promise.all([
        supabase
          .from('categories')
          .select('id, slug, name_en, name_fr, name_ar')
          .eq('is_active', true)
          .order('sort_order'),
        supabase
          .from('trades')
          .select('id, slug, name_en, name_fr, name_ar')
          .eq('is_active', true)
          .order('sort_order'),
        supabase
          .from('category_trades')
          .select('category_id, trade_id'),
      ]);

      const error =
        categoriesResult.error ?? tradesResult.error ?? linksResult.error;
      if (error) {
        return {
          status: { state: 'unavailable' as const, detail: error.message },
          categories: [],
        };
      }

      const trades = (tradesResult.data ?? []).map((trade) => ({
        id: trade.id,
        slug: trade.slug,
        nameEn: trade.name_en,
        nameFr: trade.name_fr,
        nameAr: trade.name_ar,
      }));
      const tradeById = new Map(trades.map((trade) => [trade.id, trade]));
      const categories = (categoriesResult.data ?? []).map((category) => ({
        id: category.id,
        slug: category.slug,
        nameEn: category.name_en,
        nameFr: category.name_fr,
        nameAr: category.name_ar,
        trades: (linksResult.data ?? [])
          .filter((link) => link.category_id === category.id)
          .map((link) => tradeById.get(link.trade_id))
          .filter((trade): trade is ServiceTrade => Boolean(trade)),
      }));

      return {
        status: { state: 'ready' as const },
        categories,
      };
    },
  },
  requests: {
    async create(draft: ServiceRequestDraft) {
      if (!supabase) {
        return {
          state: 'unavailable' as const,
          detail: 'Supabase is not configured.',
        };
      }
      if (
        !draft.categoryId ||
        !draft.tradeId ||
        !draft.title.trim() ||
        !draft.description.trim()
      ) {
        return {
          state: 'unavailable' as const,
          detail: 'Category, trade, title, and description are required.',
        };
      }
      if (
        draft.latitude === null ||
        draft.longitude === null ||
        !Number.isFinite(draft.latitude) ||
        !Number.isFinite(draft.longitude)
      ) {
        return {
          state: 'unavailable' as const,
          detail: 'A precise location is required with your permission.',
        };
      }
      if (![2000, 5000, 10000].includes(draft.radiusMeters)) {
        return {
          state: 'unavailable' as const,
          detail: 'The request radius is invalid.',
        };
      }

      const { data: userData, error: userError } =
        await supabase.auth.getUser();
      if (userError || !userData.user) {
        return {
          state: 'unavailable' as const,
          detail: 'Sign in before creating a request.',
        };
      }

      const { data: requestId, error } = await supabase.rpc(
        'create_service_request',
        {
          p_category_id: draft.categoryId,
          p_trade_id: draft.tradeId,
          p_title: draft.title.trim(),
          p_description: draft.description.trim(),
          p_lat: draft.latitude,
          p_lng: draft.longitude,
          p_address_text: draft.addressText,
          p_radius_meters: draft.radiusMeters,
          p_scheduled_at:
            draft.urgency === 'urgent' ? new Date().toISOString() : null,
        },
      );
      if (error || !requestId) {
        return {
          state: 'unavailable' as const,
          detail: error?.message ?? 'The backend did not create the request.',
        };
      }

      for (const photoUri of draft.photoUris) {
        const response = await fetch(photoUri);
        if (!response.ok) {
          return {
            state: 'unavailable' as const,
            detail:
              'The request was created, but one photo could not be read.',
          };
        }
        const blob = await response.blob();
        const fileName =
          `${Date.now()}-${Math.random().toString(36).slice(2)}.jpg`;
        const storagePath = `private/${requestId}/${fileName}`;
        const upload = await supabase.storage
          .from('customer-request-photos')
          .upload(storagePath, blob, {
            contentType: blob.type || 'image/jpeg',
            upsert: false,
          });
        if (upload.error) {
          return {
            state: 'unavailable' as const,
            detail:
              'The request was created, but a photo upload failed: ' +
              upload.error.message,
          };
        }
        const photoRecord = await supabase
          .from('service_request_photos')
          .insert({
            request_id: requestId,
            uploaded_by: userData.user.id,
            storage_path: storagePath,
            mime_type: blob.type || 'image/jpeg',
          });
        if (photoRecord.error) {
          return {
            state: 'unavailable' as const,
            detail:
              'The request was created, but photo metadata failed: ' +
              photoRecord.error.message,
          };
        }
      }

      return {
        state: 'ready' as const,
        detail: 'Request created and backend confirmed.',
      };
    },
    async list() {
      if (!supabase) {
        return {
          status: {
            state: 'unavailable' as const,
            detail:
              'Request data is unavailable until Supabase and the backend are configured.',
          },
          items: [],
        };
      }
      const { data, error } = await supabase
        .from('service_requests')
        .select('id, title, description, status, created_at')
        .order('created_at', { ascending: false });
      if (error) {
        return {
          status: {
            state: 'unavailable' as const,
            detail: error.message,
          },
          items: [],
        };
      }
      return {
        status: {
          state: 'ready' as const,
          detail: 'Request data loaded.',
        },
        items: (data ?? []).map((request) => ({
          id: request.id,
          title: request.title,
          description: request.description,
          status: request.status,
          createdAt: request.created_at,
        })),
      };
    },
  },
  hrayfiApplication: {
    async getStatus() {
      return {
        status: {
          state: 'unavailable',
          detail: 'Application approval status must come from the backend.',
        },
        application: 'none',
      };
    },
  },
};
