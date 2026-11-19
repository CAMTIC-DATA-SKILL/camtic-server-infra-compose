# manufacturing ERD

운영 DB `seongjang_testbed` 스키마 `manufacturing`의 참고용 ERD입니다.
컬럼·키·관계는 `schema/reference/`의 현재 구조(2026-11-02 추출)를 기준으로 했습니다. 실제 DB와 다르면 운영 DB가 기준입니다.

`opcua_sample`은 TimescaleDB hypertable입니다. 시간 컬럼은 `ts`, 청크 간격은 1일입니다. 압축·보존 정책은 없습니다.

```mermaid
erDiagram
    equipment ||--o{ equipment_node : "equipment_id"
    equipment ||--o{ alarm_event : "equipment_id"
    equipment_node ||--o{ aas_node_mapping : "equipment_id, node_id"
    equipment_node ||--o{ opcua_sample : "node_pk"
    equipment_node ||--o| equipment_latest : "node 당 최신 1행"
    equipment_node |o--o{ alarm_event : "equipment_id, node_id"

    equipment {
        text equipment_id PK
        text equipment_type
        text equipment_name
        text manufacturer
        text model_name
        text serial_number
        text aas_id
        text opcua_endpoint
        boolean enabled
        timestamptz created_at
        timestamptz updated_at
        text data_source
    }

    equipment_node {
        text equipment_id PK_FK
        text node_id PK
        integer node_pk UK
        text node_name
        text data_type
        text unit
        integer sampling_ms
        boolean enabled
        timestamptz created_at
        timestamptz updated_at
    }

    aas_node_mapping {
        bigint mapping_id PK
        text equipment_id FK
        text node_id FK
        text aas_submodel_id UK
        text aas_id_short_path UK
        text mapping_type UK
        timestamptz created_at
    }

    opcua_sample {
        timestamptz ts PK
        integer node_pk PK_FK
        float8 value_num
        boolean value_bool
        text value_text
        bigint quality
        timestamptz source_ts
        timestamptz received_at
    }

    equipment_latest {
        text equipment_id PK_FK
        text node_id PK_FK
        integer node_pk FK_UK
        timestamptz last_ts
        float8 value_num
        boolean value_bool
        text value_text
        bigint quality
        timestamptz source_ts
        timestamptz received_at
        timestamptz updated_at
    }

    alarm_event {
        bigint alarm_id PK
        text equipment_id FK
        text node_id FK
        text alarm_type
        text severity
        text message
        timestamptz started_at
        timestamptz ended_at
        text status
        timestamptz created_at
    }
```

`aas_node_mapping`의 UK는 복합 유니크 `(equipment_id, aas_submodel_id, aas_id_short_path, mapping_type)`입니다. 다이어그램의 UK 표시는 그 구성 컬럼을 가리킵니다.

## 관계

| 자식 | 부모 | 키 | ON DELETE | ON UPDATE |
|---|---|---|---|---|
| `equipment_node` | `equipment` | `equipment_id` | NO ACTION | CASCADE |
| `aas_node_mapping` | `equipment_node` | `(equipment_id, node_id)` | CASCADE | NO ACTION |
| `opcua_sample` | `equipment_node` | `node_pk` | NO ACTION | NO ACTION |
| `equipment_latest` | `equipment_node` | `(equipment_id, node_id)` | CASCADE | NO ACTION |
| `equipment_latest` | `equipment_node` | `node_pk` | NO ACTION | NO ACTION |
| `alarm_event` | `equipment` | `equipment_id` | NO ACTION | NO ACTION |
| `alarm_event` | `equipment_node` | `(equipment_id, node_id)` | NO ACTION | NO ACTION |

`alarm_event.node_id`는 NULL을 허용합니다. NULL이면 설비 단위 알람이고, 노드 FK는 검사하지 않습니다. 값이 있으면 해당 노드를 참조합니다.

`equipment_latest`는 노드와 1:0..1입니다. PK `(equipment_id, node_id)`와 `node_pk` 유니크가 노드 한 개당 최신값 한 행을 보장합니다.

## 키와 식별자

| 테이블 | 기본키 | 그 외 유니크 |
|---|---|---|
| `equipment` | `equipment_id` | — |
| `equipment_node` | `(equipment_id, node_id)` | `node_pk` (IDENTITY) |
| `aas_node_mapping` | `mapping_id` (IDENTITY) | `(equipment_id, aas_submodel_id, aas_id_short_path, mapping_type)` |
| `opcua_sample` | `(node_pk, ts)` | — |
| `equipment_latest` | `(equipment_id, node_id)` | `node_pk` |
| `alarm_event` | `alarm_id` (IDENTITY) | 부분 유니크 `alarm_event_open_uniq` |

`alarm_event_open_uniq`는 `(equipment_id, COALESCE(node_id, ''), alarm_type)`이며 `status <> 'CLEARED'`인 행에만 적용됩니다. 같은 설비·노드·종류의 진행 중 알람은 하나만 허용합니다.

## 값 제약

| 테이블 | 제약 |
|---|---|
| `equipment` | `equipment_id`는 `^[A-Za-z0-9_.-]{1,64}$`. `equipment_type`은 `ROBOT`, `PLC`, `AMR`, `SENSOR`, `MACHINE`. `data_source`는 `REAL`, `SIMULATION` (앱은 `REAL`만 사용). |
| `equipment_node` | `data_type`은 OPC-UA 스칼라 13종(`Boolean` … `DateTime`). `sampling_ms > 0`. `enabled`로 수집 여부를 결정합니다. |
| `aas_node_mapping` | `mapping_type`은 `CURRENT_VALUE`, `TIME_SERIES`, `STATUS`. |
| `opcua_sample` | `value_num`, `value_bool`, `value_text` 중 non-null은 최대 1개. `quality`는 0 이상 4294967295 이하. 중복 `(node_pk, ts)`는 `ON CONFLICT DO NOTHING`. |
| `alarm_event` | `alarm_type`은 `THRESHOLD`, `COMM_LOSS`, `BAD_QUALITY`, `UNCERTAIN_QUALITY`, `STALE`, `OTHER`. `severity`는 `INFO`, `WARNING`, `CRITICAL`. `status`는 `ACTIVE`, `ACKED`, `CLEARED`. `status = 'CLEARED'`일 때만 `ended_at`이 채워지고, `ended_at`은 `started_at` 이상입니다. |

## 보조 인덱스

| 인덱스 | 컬럼 |
|---|---|
| `equipment_aas_id_idx` | `equipment(aas_id)` |
| `aas_node_mapping_node_idx` | `(equipment_id, node_id)` |
| `aas_node_mapping_property_idx` | `(aas_submodel_id, aas_id_short_path)` |
| `opcua_sample_ts_idx` | `ts DESC` |
| `alarm_event_equipment_started_idx` | `(equipment_id, started_at DESC)` |
| `alarm_event_recent_idx` | `started_at DESC` |
