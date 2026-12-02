# FIXGAD Phase 2 ER Diagram

```mermaid
erDiagram
  AUTH_USERS ||--|| PROFILES : has
  PROFILES ||--o{ USER_ROLES : has
  PROFILES ||--o| CUSTOMER_PROFILES : has
  PROFILES ||--o{ HRAYFI_APPLICATIONS : submits
  PROFILES ||--o| HRAYFI_PROFILES : becomes
  HRAYFI_PROFILES ||--o{ HRAYFI_SERVICE_AREAS : defines
  TRADES ||--o{ CATEGORY_TRADE : mapped
  CATEGORIES ||--o{ CATEGORY_TRADE : mapped
  PROFILES ||--o{ SERVICE_REQUESTS : creates
  CATEGORIES ||--o{ SERVICE_REQUESTS : categorizes
  TRADES ||--o{ SERVICE_REQUESTS : requires
  SERVICE_REQUESTS ||--o{ SERVICE_REQUEST_PHOTOS : includes
  HRAYFI_PROFILES ||--o{ OFFERS : submits
  SERVICE_REQUESTS ||--o{ OFFERS : receives
  SERVICE_REQUESTS ||--o| BOOKINGS : produces
  OFFERS ||--o| BOOKINGS : accepted_for
  BOOKINGS ||--|| CONVERSATIONS : opens
  CONVERSATIONS ||--o{ CONVERSATION_PARTICIPANTS : has
  PROFILES ||--o{ CONVERSATION_PARTICIPANTS : joins
  CONVERSATIONS ||--o{ MESSAGES : contains
  PROFILES ||--o{ MESSAGES : sends
  BOOKINGS ||--o{ REVIEWS : reviewed_by
  PROFILES ||--o{ NOTIFICATIONS : receives
  PROFILES ||--o| WALLET_ACCOUNTS : owns
  WALLET_ACCOUNTS ||--o{ WALLET_TRANSACTIONS : ledger
  BOOKINGS ||--o{ COMMISSIONS : incurs
  PROFILES ||--o{ REPORTS : submits
  PROFILES ||--o{ ADMIN_AUDIT_LOGS : audited_as

  PROFILES {
    uuid id PK
    text full_name
    text phone
    text avatar_url
    text locale
    text status
  }
  USER_ROLES {
    uuid id PK
    uuid profile_id FK
    enum role
  }
  HRAYFI_APPLICATIONS {
    uuid id PK
    uuid profile_id FK
    enum status
    timestamptz reviewed_at
  }
  HRAYFI_PROFILES {
    uuid profile_id PK
    geography location
    int radius_meters
    timestamptz approved_at
  }
  SERVICE_REQUESTS {
    uuid id PK
    uuid customer_id FK
    uuid category_id FK
    uuid trade_id FK
    enum status
    geography location
  }
  OFFERS {
    uuid id PK
    uuid request_id FK
    uuid hrayfi_profile_id FK
    enum status
    numeric proposed_price
  }
  BOOKINGS {
    uuid id PK
    uuid request_id FK
    uuid offer_id FK
    enum status
  }
  CONVERSATIONS {
    uuid id PK
    uuid booking_id FK
  }
  MESSAGES {
    uuid id PK
    uuid conversation_id FK
    uuid sender_id FK
  }
  COMMISSIONS {
    uuid id PK
    uuid booking_id FK
    numeric amount
  }
  WALLET_ACCOUNTS {
    uuid profile_id PK
    numeric balance
  }
