import { useMemo, useState } from 'react';
import {
  Box,
  Button,
  DmIcon,
  Dropdown,
  Icon,
  Input,
  Modal,
  Section,
  Stack,
} from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';
import { useBackend } from '../../backend';
import { ZONE_NAMES } from './BodyPreview';
import type { ProstheticData } from './ProstheticPicker';

type BodyItem = {
  path: string;
  name: string;
  desc?: string;
  icon: string;
  icon_state: string;
  zone?: string;
  slot?: string;
  organ_origin?: string;
  conflict_role?: 'cns_rebooter' | 'neural_jumpstarter';
};

type Organ = BodyItem & {
  slot: string;
  vital: BooleanLike;
  unremovable: BooleanLike;
  missing: BooleanLike;
  can_restore: BooleanLike;
  can_reset: BooleanLike;
};

type Augmentation = {
  zone: string;
  zone_name: string;
  status_name: string;
  company?: string;
  status?: string;
  kind: string;
};

const BODY_KINDS = {
  biochip: 'Биочип',
  implant: 'Киберимплант',
  organ: 'Орган',
};

type BodyOption = BodyItem & {
  id: string;
  kind: keyof typeof BODY_KINDS;
  paired: BooleanLike;
  organ_origins?: string[] | null;
  species_restrictions?: string[];
};

export type BodyPickerTarget = {
  zone: string;
  organSlot?: string;
};

const replacesBodyItem = (next: BodyItem, current: BodyItem) => {
  if (!next.slot || next.slot !== current.slot) {
    return false;
  }
  return (
    !next.conflict_role ||
    !current.conflict_role ||
    next.conflict_role === current.conflict_role
  );
};

export const ImplantConflictWarning = (props: { implants: BodyItem[] }) => {
  const roles = new Set(props.implants.map((item) => item.conflict_role));
  if (!roles.has('cns_rebooter') || !roles.has('neural_jumpstarter')) {
    return null;
  }
  return (
    <Box color="average" p={1}>
      <Icon name="exclamation-triangle" mr={0.5} />
      CNS Rebooter и Neural Jumpstarter обычно занимают один слот. Через Custom
      Equipment можно установить оба.
    </Box>
  );
};

export type OutfitBodyData = ProstheticData & {
  available_zones?: string[];
  target_species?: string;
  body_catalog?: BodyOption[];
  body_dirty?: BooleanLike;
  character_preview_icon?: string;
  implants?: BodyItem[];
  augmentations?: Augmentation[];
  organs?: Organ[];
};

const SUBZONES: Record<string, string> = {
  r_arm: 'r_hand',
  l_arm: 'l_hand',
  r_leg: 'r_foot',
  l_leg: 'l_foot',
};

export function OutfitBodyPanel(props: {
  zone: string;
  onSelect: (zone: string) => void;
  onAdd: (target: BodyPickerTarget) => void;
  onEditProsthetic: (zone: string) => void;
}) {
  const { act, data } = useBackend<OutfitBodyData>();
  const { zone, onSelect, onAdd } = props;
  const available = !!data.available_zones?.includes(zone);
  const organs = data.organs?.filter((item) => item.zone === zone) || [];
  const implants =
    data.implants?.filter((item) => !zone || item.zone === zone) || [];
  const augments =
    data.augmentations?.filter(
      (item) => item.kind === 'external' && (!zone || item.zone === zone),
    ) || [];
  const subzone = SUBZONES[zone];
  const mainZone = Object.keys(SUBZONES).find((key) => SUBZONES[key] === zone);

  return (
    <Section
      fill
      scrollable
      title={ZONE_NAMES[zone] || 'Тело'}
      buttons={
        zone && (
          <Button
            icon="list"
            tooltip="Все импланты"
            onClick={() => onSelect('')}
          />
        )
      }
    >
      <Stack vertical>
        {!!zone && (
          <Stack.Item>
            <Stack wrap>
              {(subzone || mainZone) && (
                <Stack.Item>
                  <Button
                    content={ZONE_NAMES[subzone || mainZone!]}
                    onClick={() => onSelect(subzone || mainZone!)}
                  />
                </Stack.Item>
              )}
              <Stack.Item>
                <Button
                  icon="plus"
                  content="Добавить"
                  disabled={!available}
                  onClick={() => onAdd({ zone })}
                />
              </Stack.Item>
              <Stack.Item>
                <Button
                  icon="robot"
                  content="Протез / аугментация"
                  disabled={!data.prosthetic_zones?.[zone]}
                  onClick={() => props.onEditProsthetic(zone)}
                />
              </Stack.Item>
            </Stack>
          </Stack.Item>
        )}
        {augments.map((item) => (
          <Stack.Item key={item.zone}>
            <Stack align="center">
              <Stack.Item grow>
                {item.zone_name} · {item.status_name}
                {item.company && ` (${item.company})`}
              </Stack.Item>
              <Stack.Item>
                <Button
                  icon="undo"
                  tooltip="Восстановить часть тела по умолчанию"
                  onClick={() =>
                    act('remove_augmentation', { zone: item.zone })
                  }
                />
              </Stack.Item>
            </Stack>
          </Stack.Item>
        ))}
        {!!organs.length && (
          <Stack.Item color="label" bold>
            Органы
          </Stack.Item>
        )}
        {organs.map((organ) => (
          <Stack.Item key={organ.slot}>
            <Stack align="center">
              <Stack.Item>
                <DmIcon
                  icon={organ.icon}
                  icon_state={organ.icon_state}
                  width="26px"
                  height="26px"
                />
              </Stack.Item>
              <Stack.Item grow color={organ.missing ? 'label' : undefined}>
                {organ.name}
                {!!organ.missing && ' · отсутствует'}
                {organ.organ_origin && (
                  <Box color="label" fontSize={0.85}>
                    {organ.organ_origin}
                  </Box>
                )}
              </Stack.Item>
              <Stack.Item>
                <Button
                  icon="exchange-alt"
                  tooltip="Выбрать другой орган для этого слота"
                  onClick={() => onAdd({ zone, organSlot: organ.slot })}
                />
                {!!organ.can_reset && !organ.missing && (
                  <Button
                    icon="undo"
                    tooltip="Вернуть стандартный орган"
                    onClick={() => act('reset_organ', { slot: organ.slot })}
                  />
                )}
                {organ.missing ? (
                  <Button
                    icon="plus"
                    tooltip="Восстановить орган"
                    disabled={!available || !organ.can_restore}
                    onClick={() =>
                      act('set_organ_removed', {
                        slot: organ.slot,
                        removed: false,
                      })
                    }
                  />
                ) : organ.vital ? (
                  <Button.Confirm
                    icon="trash"
                    color="bad"
                    tooltip="Удалить жизненно важный орган"
                    confirmContent="Удалить?"
                    disabled={!!organ.unremovable}
                    onClick={() =>
                      act('set_organ_removed', {
                        slot: organ.slot,
                        removed: true,
                      })
                    }
                  />
                ) : (
                  <Button
                    icon="trash"
                    color="transparent"
                    tooltip="Удалить орган"
                    disabled={!!organ.unremovable}
                    onClick={() =>
                      act('set_organ_removed', {
                        slot: organ.slot,
                        removed: true,
                      })
                    }
                  />
                )}
              </Stack.Item>
            </Stack>
          </Stack.Item>
        ))}
        <Stack.Item color="label" bold>
          Импланты
        </Stack.Item>
        {implants.length === 0 && (
          <Stack.Item color="label">Имплантов нет</Stack.Item>
        )}
        {implants.map((item) => (
          <Stack.Item key={`${item.zone || ''}|${item.path}`}>
            <Stack align="center">
              <Stack.Item>
                <DmIcon
                  icon={item.icon}
                  icon_state={item.icon_state}
                  width="26px"
                  height="26px"
                />
              </Stack.Item>
              <Stack.Item grow>
                {item.name}
                {!zone && item.zone && (
                  <Box color="label" fontSize={0.85}>
                    {ZONE_NAMES[item.zone] || item.zone}
                  </Box>
                )}
              </Stack.Item>
              <Stack.Item>
                <Button
                  icon="times"
                  tooltip="Снять имплант"
                  onClick={() =>
                    act('remove_implant', { ref: item.path, zone: item.zone })
                  }
                />
              </Stack.Item>
            </Stack>
          </Stack.Item>
        ))}
      </Stack>
    </Section>
  );
}

export function OutfitBodyPicker(props: {
  target: BodyPickerTarget;
  favoritePaths: string[];
  favoritesReady: boolean;
  onToggleFavorite: (path: string) => void;
  onClose: () => void;
}) {
  const { act, data } = useBackend<OutfitBodyData>();
  const { zone: selectedZone, organSlot } = props.target;
  const [search, setSearch] = useState('');
  const [kind, setKind] = useState<'' | keyof typeof BODY_KINDS>(
    organSlot ? 'organ' : '',
  );
  const [organOrigin, setOrganOrigin] = useState('');
  const [selected, setSelected] = useState<BodyOption[]>([]);
  const [selectedOnly, setSelectedOnly] = useState(false);
  const [previewId, setPreviewId] = useState('');
  const [favoritesOnly, setFavoritesOnly] = useState(false);
  const catalog = useMemo(
    () =>
      (data.body_catalog || [])
        .slice()
        .sort((a, b) => a.name.localeCompare(b.name, 'ru')),
    [data.body_catalog],
  );
  const needle = search.trim().toLowerCase();
  const availableOptions = catalog.filter((option) => {
    const { zone, paired, species_restrictions } = option;
    return (
      (organSlot
        ? option.kind === 'organ' && option.slot === organSlot
        : !selectedZone ||
          selectedZone === zone ||
          (!!paired && selectedZone === 'l_leg')) &&
      (!zone || data.available_zones?.includes(zone)) &&
      (!paired || data.available_zones?.includes('l_leg')) &&
      (!species_restrictions?.length ||
        species_restrictions.includes(data.target_species || ''))
    );
  });
  const origins = new Set(
    availableOptions
      .filter((option) => option.kind === 'organ')
      .flatMap((option) => option.organ_origins || []),
  );
  const catalogOptions = availableOptions.filter((option) => {
    const { zone, organ_origin } = option;
    const organOrigins = option.organ_origins || [];
    return (
      (!kind || kind === option.kind) &&
      (!favoritesOnly || props.favoritePaths.includes(option.path)) &&
      (!organOrigin || organOrigins.includes(organOrigin)) &&
      [
        option.name,
        option.path,
        zone && ZONE_NAMES[zone],
        organ_origin,
        ...organOrigins,
      ].some((text) => text?.toLowerCase().includes(needle))
    );
  });
  const options = selectedOnly ? selected : catalogOptions;
  const preview =
    options.find((option) => option.id === previewId) || options[0];
  const selectedImplants = selected.filter((item) => item.kind === 'implant');
  const plannedImplants = [
    ...(data.implants || []).filter(
      (item) => !selectedImplants.some((next) => replacesBodyItem(next, item)),
    ),
    ...selectedImplants,
  ];
  const describePlacement = (option: BodyOption) =>
    option.paired ? 'Обе ноги' : (option.zone && ZONE_NAMES[option.zone]) || '';

  return (
    <Modal onEscape={props.onClose}>
      <Box
        width="690px"
        style={{
          maxWidth: 'calc(100vw - 32px)',
          maxHeight: 'calc(100vh - 24px)',
          overflowY: 'auto',
        }}
      >
        <Section
          title={
            organSlot
              ? 'Заменить орган'
              : selectedZone
                ? `Добавить · ${ZONE_NAMES[selectedZone]}`
                : 'Добавить импланты и органы'
          }
          buttons={
            <Button icon="times" tooltip="Закрыть" onClick={props.onClose} />
          }
        >
          {!selectedOnly && (
            <Input
              fluid
              autoFocus
              placeholder="Поиск по названию импланта или органа…"
              value={search}
              onChange={setSearch}
            />
          )}
          <Box my={1}>
            <Button
              icon="list"
              selected={!selectedOnly}
              content="Каталог"
              onClick={() => setSelectedOnly(false)}
            />
            <Button
              icon="check-square"
              selected={selectedOnly}
              content={`Выбранные (${selected.length})`}
              onClick={() => setSelectedOnly(true)}
            />
          </Box>
          {!selectedOnly && (
            <Box mb={1}>
              <Button
                icon="star"
                selected={favoritesOnly}
                disabled={!props.favoritesReady}
                content="Избранное"
                onClick={() => setFavoritesOnly(!favoritesOnly)}
              />
              {!organSlot && (
                <>
                  <Button
                    selected={kind === ''}
                    content="Все"
                    onClick={() => {
                      setKind('');
                      setOrganOrigin('');
                    }}
                  />
                  {(Object.keys(BODY_KINDS) as BodyOption['kind'][])
                    .filter((key) => !selectedZone || key !== 'biochip')
                    .map((key) => (
                      <Button
                        key={key}
                        selected={kind === key}
                        content={BODY_KINDS[key]}
                        onClick={() => {
                          setKind(key);
                          setOrganOrigin('');
                        }}
                      />
                    ))}
                </>
              )}
            </Box>
          )}
          {!selectedOnly && kind === 'organ' && origins.size > 0 && (
            <Box mb={1}>
              <Dropdown
                selected={organOrigin || 'Все виды и компоненты'}
                options={[
                  { displayText: 'Все виды и компоненты', value: '' },
                  ...Array.from(origins).sort((a, b) =>
                    a.localeCompare(b, 'ru'),
                  ),
                ]}
                onSelected={setOrganOrigin}
              />
            </Box>
          )}
          <Stack height="min(48vh, 360px)">
            <Stack.Item grow basis={0}>
              <div
                key={selectedOnly ? 'selected' : 'catalog'}
                role="region"
                aria-label="Результаты поиска"
                tabIndex={0}
                style={{
                  height: '100%',
                  overflowY: 'auto',
                  scrollbarGutter: 'stable',
                  paddingRight: '4px',
                }}
              >
                {options.length === 0 && (
                  <Box color="label">
                    {selectedOnly
                      ? 'Список выбранных пуст'
                      : 'Ничего не найдено'}
                  </Box>
                )}
                {options.map((option) => {
                  const checked = selected.some(
                    (item) => item.id === option.id,
                  );
                  const placement = describePlacement(option);
                  return (
                    <Button
                      fluid
                      ellipsis
                      mb={0.25}
                      key={option.id}
                      icon={
                        selectedOnly
                          ? 'times'
                          : checked
                            ? 'check-square'
                            : 'square'
                      }
                      tooltip={selectedOnly ? 'Убрать из выбранных' : undefined}
                      selected={checked}
                      textAlign="left"
                      onMouseEnter={() => setPreviewId(option.id)}
                      onClick={() => {
                        setPreviewId(option.id);
                        setSelected((current) =>
                          checked
                            ? current.filter((item) => item.id !== option.id)
                            : [
                                ...current.filter(
                                  (item) =>
                                    item.kind !== option.kind ||
                                    !replacesBodyItem(option, item),
                                ),
                                option,
                              ],
                        );
                      }}
                    >
                      {[option.name, option.organ_origin, placement]
                        .filter(Boolean)
                        .join(' · ')}
                    </Button>
                  );
                })}
              </div>
            </Stack.Item>
            <Stack.Item basis="220px">
              <Section
                fill
                scrollable
                title="Предпросмотр"
                buttons={
                  preview && (
                    <Button
                      icon={
                        props.favoritePaths.includes(preview.path)
                          ? 'star'
                          : 'star-o'
                      }
                      selected={props.favoritePaths.includes(preview.path)}
                      disabled={!props.favoritesReady}
                      tooltip="Добавить или убрать из избранного"
                      onClick={() => props.onToggleFavorite(preview.path)}
                    />
                  )
                }
              >
                {preview && (
                  <Stack vertical>
                    <Stack.Item align="center">
                      <DmIcon
                        key={preview.id}
                        icon={preview.icon}
                        icon_state={preview.icon_state}
                        width="80px"
                        height="80px"
                        style={{ imageRendering: 'pixelated' }}
                      />
                    </Stack.Item>
                    <Stack.Item bold>{preview.name}</Stack.Item>
                    <Stack.Item color="label">
                      {[
                        BODY_KINDS[preview.kind],
                        preview.organ_origin,
                        describePlacement(preview),
                      ]
                        .filter(Boolean)
                        .join(' · ')}
                    </Stack.Item>
                    {!!preview.desc && <Stack.Item>{preview.desc}</Stack.Item>}
                  </Stack>
                )}
              </Section>
            </Stack.Item>
          </Stack>
          <ImplantConflictWarning implants={plannedImplants} />
          <Button
            fluid
            mt={1}
            icon="plus"
            color="good"
            disabled={!selected.length}
            content={
              organSlot
                ? 'Заменить орган'
                : `Добавить выбранное (${selected.length})`
            }
            onClick={() => {
              act('add_implant', { ids: selected.map((item) => item.id) });
              props.onClose();
            }}
          />
        </Section>
      </Box>
    </Modal>
  );
}
