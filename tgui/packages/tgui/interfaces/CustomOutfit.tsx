import { type ChangeEvent, useEffect, useRef, useState } from 'react';
import {
  Box,
  Button,
  DmIcon,
  Icon,
  Section,
  Stack,
  Tooltip,
} from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';
import { useBackend } from '../backend';
import { Window } from '../layouts';
import {
  type BodyPickerTarget,
  ImplantConflictWarning,
  type OutfitBodyData,
  OutfitBodyPanel,
  OutfitBodyPicker,
} from './CustomOutfit/BodyEditor';
import { OutfitBodyPreview } from './CustomOutfit/BodyPreview';
import { OutfitFavorites, useOutfitFavorites } from './CustomOutfit/Favorites';
import {
  type DraggedOutfitItem,
  InventoryDragSource,
  InventoryDropTarget,
  type InventoryLocation,
  movableSlots,
} from './CustomOutfit/InventoryDrag';
import {
  type InventoryDestination,
  OutfitInventoryPicker,
} from './CustomOutfit/InventoryPicker';
import { OutfitProstheticPicker } from './CustomOutfit/ProstheticPicker';

type OutfitItem = {
  path?: string;
  name?: string;
  desc?: string;
  icon?: string;
  icon_state?: string;
  id_card?: BooleanLike;
  is_mod?: BooleanLike;
};

type ItemStack = {
  path: string;
  name: string;
  icon: string;
  icon_state: string;
  count?: number;
  is_storage?: BooleanLike;
  storage_items?: ItemStack[];
};

type Reagent = { name: string; amount: number };
type DraftChange = {
  id: string;
  label: string;
  before?: string;
  after?: string;
};

interface CustomOutfitData extends OutfitBodyData {
  outfit?: Record<string, OutfitItem | undefined> & { id?: OutfitItem };
  backpack_items?: ItemStack[];
  belt_items?: ItemStack[];
  target_name?: string;
  target_valid?: BooleanLike;
  can_edit_id_card?: BooleanLike;
  draft_changes?: DraftChange[];
  can_undo?: BooleanLike;
  can_fill_backpack?: BooleanLike;
  can_fill_belt?: BooleanLike;
  has_dental_implant?: BooleanLike;
  dental_reagents?: Reagent[];
  /** JSON payload sent by the server for a client-side save */
  save_file_json?: string;
  /** Filename suggested by the server for the save */
  save_file_name?: string;
  save_destination?: 'file' | 'favorite';
  save_request_id?: number;
}

type SlotDef = {
  name: string;
  icon: string;
  iconRot?: number;
  slot: string;
};

// Slots that depend on another slot being filled. If the parent slot is empty,
// the dependent slot is locked (greyed out) and auto-cleared.
const SLOT_DEPENDENCY: Record<string, string> = {
  suit_store: 'suit',
  belt: 'uniform',
  id: 'uniform',
  pda: 'uniform',
  l_pocket: 'uniform',
  r_pocket: 'uniform',
};

const SLOT_ROWS: SlotDef[][] = [
  [
    { name: 'Головной убор', icon: 'hard-hat', slot: 'head' },
    { name: 'Очки', icon: 'glasses', slot: 'glasses' },
    { name: 'Левое ухо', icon: 'headphones-alt', slot: 'l_ear' },
  ],
  [
    { name: 'Шея', icon: 'stethoscope', slot: 'neck' },
    { name: 'Маска', icon: 'theater-masks', slot: 'mask' },
    { name: 'Правое ухо', icon: 'headphones-alt', slot: 'r_ear' },
  ],
  [
    { name: 'Униформа', icon: 'tshirt', slot: 'uniform' },
    { name: 'Костюм', icon: 'user-tie', slot: 'suit' },
    { name: 'Перчатки', icon: 'mitten', slot: 'gloves' },
  ],
  [
    { name: 'Слот костюма', icon: 'briefcase-medical', slot: 'suit_store' },
    { name: 'Спина', icon: 'shopping-bag', slot: 'back' },
    { name: 'ID', icon: 'id-card-o', slot: 'id' },
    { name: 'КПК', icon: 'mobile-alt', slot: 'pda' },
  ],
  [
    { name: 'Пояс', icon: 'band-aid', slot: 'belt' },
    { name: 'Левая рука', icon: 'hand-paper', slot: 'l_hand' },
    { name: 'Правая рука', icon: 'hand-paper', slot: 'r_hand' },
  ],
  [
    { name: 'Обувь', icon: 'socks', slot: 'shoes' },
    {
      name: 'Левый карман',
      icon: 'envelope-open-o',
      iconRot: 180,
      slot: 'l_pocket',
    },
    {
      name: 'Правый карман',
      icon: 'envelope-open-o',
      iconRot: 180,
      slot: 'r_pocket',
    },
  ],
];

export const CustomOutfit = () => {
  const { act, data } = useBackend<CustomOutfitData>();
  const fileInputRef = useRef<HTMLInputElement>(null);
  const lastSavedRef = useRef<number | undefined>(undefined);
  const favorites = useOutfitFavorites();
  const pendingPreset = useRef('');
  const [favoritesOpen, setFavoritesOpen] = useState(false);
  const [presetSaving, setPresetSaving] = useState(false);
  const [dragged, setDragged] = useState<DraggedOutfitItem | null>(null);

  // Server asked the client to save a file: download it locally and ack.
  useEffect(() => {
    const { save_file_json: json, save_request_id: id } = data;
    if (!json || !id || lastSavedRef.current === id) {
      return;
    }
    lastSavedRef.current = id;
    if (data.save_destination === 'favorite') {
      if (pendingPreset.current) {
        favorites.saveOutfit(pendingPreset.current, json);
        pendingPreset.current = '';
        setPresetSaving(false);
      }
    } else {
      const blob = new Blob([json], { type: 'application/json' });
      Byond.saveBlob(
        blob,
        data.save_file_name || 'Custom Outfit.json',
        '.json',
      );
    }
    act('save_ack', { id });
  }, [
    data.save_file_json,
    data.save_file_name,
    data.save_destination,
    data.save_request_id,
  ]);

  const onFileSelected = async (event: ChangeEvent<HTMLInputElement>) => {
    const file = event.target.files?.[0];
    // Reset so picking the same file twice still fires onChange.
    event.target.value = '';
    if (!file) {
      return;
    }
    try {
      const json = await file.text();
      act('load_data', { json });
    } catch {
      // Ignore unreadable files.
    }
  };

  const [tab, setTab] = useState<'body' | 'backpack' | 'belt'>('body');
  const [zone, setZone] = useState('');
  const [bodyPicker, setBodyPicker] = useState<BodyPickerTarget | null>(null);
  const [prostheticZone, setProstheticZone] = useState('');
  const [inventoryDestination, setInventoryDestination] =
    useState<InventoryDestination | null>(null);
  const inventoryItems =
    inventoryDestination?.container === 'backpack'
      ? data.backpack_items
      : data.belt_items;
  const destinationItems = inventoryDestination?.parent
    ? inventoryItems?.find((item) => item.path === inventoryDestination.parent)
        ?.storage_items
    : inventoryItems;
  const moveItem = (to: InventoryLocation) => {
    if (dragged && dragged.from !== to) {
      act('move_item', { from: dragged.from, to, path: dragged.path });
      setDragged(null);
    }
  };
  const selectZone = (zone: string) => {
    setZone(zone);
    setTab('body');
  };
  const previewZones = [
    ...(data.available_zones || []),
    ...(data.augmentations || [])
      .filter((item) => item.status === 'amputated')
      .map((item) => item.zone),
  ];
  const hasDental = data.has_dental_implant;
  const dentalList = data.dental_reagents || [];
  const dentalTooltip = hasDental
    ? dentalList
        .map((reagent) => `${reagent.name}: ${reagent.amount}u`)
        .join('\n')
    : 'Добавить реагенты в зубной имплант';

  return (
    <Window title="Custom Equipment" width={1120} height={730} theme="admin">
      <Window.Content>
        <Stack fill>
          <Stack.Item grow={5} basis={0}>
            <Section fill scrollable title="Слоты">
              <Stack vertical>
                {SLOT_ROWS.map((row, rowIndex) => (
                  <Stack.Item key={rowIndex}>
                    <Stack>
                      {row.map((slot) => (
                        <OutfitSlot
                          key={slot.slot}
                          {...slot}
                          dragged={dragged}
                          setDragged={setDragged}
                          onDrop={moveItem}
                        />
                      ))}
                    </Stack>
                  </Stack.Item>
                ))}
              </Stack>
            </Section>
          </Stack.Item>

          <Stack.Item grow={4} basis={0}>
            <Stack fill vertical>
              <Stack.Item grow>
                <Section
                  fill
                  scrollable
                  title={data.target_name || 'Персонаж'}
                  buttons={
                    <>
                      <Button
                        icon="file-upload"
                        tooltip="Загрузить из файла"
                        tooltipPosition="left"
                        onClick={() => fileInputRef.current?.click()}
                      />
                      <Button
                        icon="save"
                        disabled={presetSaving}
                        tooltip="Сохранить в файл"
                        tooltipPosition="left"
                        onClick={() => act('save')}
                      />
                      <Button
                        icon="star"
                        tooltip="Избранные комплекты"
                        tooltipPosition="left"
                        onClick={() => setFavoritesOpen(true)}
                      />
                      <input
                        ref={fileInputRef}
                        type="file"
                        accept=".json,application/json"
                        style={{ display: 'none' }}
                        onChange={onFileSelected}
                      />
                      <Button
                        icon="check"
                        color="good"
                        disabled={!data.target_valid}
                        tooltip="Применить снаряжение на персонажа"
                        tooltipPosition="left"
                        onClick={() => act('apply')}
                      />
                    </>
                  }
                >
                  <Stack vertical>
                    <Stack.Item>
                      <OutfitBodyPreview
                        icon={data.character_preview_icon}
                        zone={zone}
                        zones={previewZones}
                        onSelect={selectZone}
                      />
                    </Stack.Item>
                    <ImplantConflictWarning implants={data.implants || []} />
                    <Stack.Item>
                      <DraftReview
                        changes={data.draft_changes || []}
                        canUndo={!!data.can_undo}
                        onUndo={() => act('undo')}
                      />
                    </Stack.Item>
                    <Stack.Item>
                      <Button
                        fluid
                        mb={1}
                        icon="pills"
                        iconColor={hasDental ? 'good' : 'gray'}
                        content="Зубной имплант"
                        tooltip={dentalTooltip}
                        onClick={() => act('dental_implant')}
                      />
                    </Stack.Item>
                  </Stack>
                </Section>
              </Stack.Item>
            </Stack>
          </Stack.Item>

          <Stack.Item grow={4} basis={0}>
            <Stack fill vertical>
              <Stack.Item>
                <Stack align="center">
                  <Stack.Item grow>
                    <Button
                      icon="user"
                      selected={tab === 'body'}
                      onClick={() => setTab('body')}
                    >
                      Тело
                    </Button>
                    <Box inline>
                      <InventoryDropTarget
                        location={
                          data.can_fill_backpack ? 'backpack' : undefined
                        }
                        dragged={dragged}
                        onDrop={moveItem}
                      >
                        <Button
                          icon="shopping-bag"
                          selected={tab === 'backpack'}
                          onClick={() => setTab('backpack')}
                        >
                          Рюкзак
                        </Button>
                      </InventoryDropTarget>
                    </Box>
                    <Box inline>
                      <InventoryDropTarget
                        location={data.can_fill_belt ? 'belt' : undefined}
                        dragged={dragged}
                        onDrop={moveItem}
                      >
                        <Button
                          icon="toolbox"
                          selected={tab === 'belt'}
                          onClick={() => setTab('belt')}
                        >
                          Пояс
                        </Button>
                      </InventoryDropTarget>
                    </Box>
                  </Stack.Item>
                  {tab === 'body' && (
                    <Stack.Item>
                      <Button
                        icon="plus"
                        color="good"
                        tooltip="Добавить импланты и органы"
                        onClick={() => setBodyPicker({ zone: '' })}
                      />
                    </Stack.Item>
                  )}
                </Stack>
              </Stack.Item>
              <Stack.Item grow basis={0}>
                {tab === 'body' ? (
                  <OutfitBodyPanel
                    zone={zone}
                    onSelect={selectZone}
                    onAdd={setBodyPicker}
                    onEditProsthetic={setProstheticZone}
                  />
                ) : (
                  <InventoryContents
                    key={tab}
                    container={tab}
                    onAdd={setInventoryDestination}
                    dragged={dragged}
                    setDragged={setDragged}
                    onDrop={moveItem}
                  />
                )}
              </Stack.Item>
            </Stack>
          </Stack.Item>
        </Stack>
        {bodyPicker && (
          <OutfitBodyPicker
            target={bodyPicker}
            favoritePaths={favorites.implants}
            favoritesReady={favorites.ready}
            onToggleFavorite={favorites.toggleImplant}
            onClose={() => setBodyPicker(null)}
          />
        )}
        {prostheticZone && (
          <OutfitProstheticPicker
            zone={prostheticZone}
            onClose={() => setProstheticZone('')}
          />
        )}
        {inventoryDestination && (
          <OutfitInventoryPicker
            destination={inventoryDestination}
            storedItems={destinationItems || []}
            onClose={() => setInventoryDestination(null)}
          />
        )}
        {favoritesOpen && (
          <OutfitFavorites
            outfits={favorites.outfits}
            ready={favorites.ready}
            saving={presetSaving}
            onSave={(name) => {
              if (!pendingPreset.current) {
                pendingPreset.current = name;
                setPresetSaving(true);
                act('favorite_save');
              }
            }}
            onLoad={(json) => {
              act('load_data', { json });
              setFavoritesOpen(false);
            }}
            onRemove={favorites.removeOutfit}
            onClose={() => setFavoritesOpen(false)}
          />
        )}
      </Window.Content>
    </Window>
  );
};

type InventoryDragProps = {
  dragged: DraggedOutfitItem | null;
  setDragged: (item: DraggedOutfitItem | null) => void;
  onDrop: (to: InventoryLocation) => void;
};

const OutfitSlot = (props: SlotDef & InventoryDragProps) => {
  const { name, icon, iconRot = 0, slot } = props;
  const { act, data } = useBackend<CustomOutfitData>();
  const currItem = data.outfit?.[slot];
  const dependencySlot = SLOT_DEPENDENCY[slot];
  const parentItem = dependencySlot ? data.outfit?.[dependencySlot] : null;
  const locked = dependencySlot ? !parentItem?.path : false;
  const source = locked ? undefined : movableSlots[slot];
  const destination =
    source ||
    (slot === 'back' && data.can_fill_backpack ? 'backpack' : undefined) ||
    (slot === 'belt' && data.can_fill_belt ? 'belt' : undefined);

  return (
    <Stack.Item grow basis={0}>
      <Stack vertical>
        <Stack.Item>
          <Box
            textAlign="center"
            fontSize={0.8}
            color="label"
            opacity={locked ? 0.4 : 0.8}
          >
            <Icon name={icon} rotation={iconRot} mr={0.5} />
            {name}
          </Box>
        </Stack.Item>
        <Stack.Item>
          <Tooltip
            content={
              locked
                ? dependencySlot === 'suit'
                  ? 'Нужен костюм'
                  : 'Нужна униформа'
                : null
            }
            position="top"
          >
            <Box
              position="relative"
              height="48px"
              backgroundColor="rgba(0,0,0,0.3)"
              style={{ borderRadius: '4px' }}
              opacity={locked ? 0.5 : 1}
            >
              <InventoryDropTarget
                location={destination}
                dragged={props.dragged}
                onDrop={props.onDrop}
              >
                <InventoryDragSource
                  item={
                    source && currItem?.path
                      ? { from: source, path: currItem.path }
                      : undefined
                  }
                  setDragged={props.setDragged}
                >
                  <Button
                    fluid
                    disabled={locked}
                    color="transparent"
                    tooltip={currItem?.name || name}
                    onClick={() => act('click', { slot })}
                    style={{ height: '48px', textAlign: 'center' }}
                  >
                    {currItem?.icon ? (
                      <DmIcon
                        width="36px"
                        height="36px"
                        icon={currItem.icon}
                        icon_state={currItem.icon_state || ''}
                      />
                    ) : (
                      <Icon
                        name={icon}
                        rotation={iconRot}
                        size={1.5}
                        color="gray"
                      />
                    )}
                  </Button>
                </InventoryDragSource>
              </InventoryDropTarget>
              {!!currItem?.path && !locked && (
                <Box position="absolute" top="0" right="0">
                  <Button
                    icon="times"
                    fontSize={0.75}
                    color="transparent"
                    tooltip="Очистить слот"
                    onClick={() => act('clear', { slot })}
                  />
                </Box>
              )}
              {slot === 'id' && (
                <Box position="absolute" bottom="0" right="0">
                  <Button
                    icon="key"
                    fontSize={0.75}
                    color="blue"
                    aria-label="Настроить доступ ID-карты"
                    tooltip={
                      currItem?.path
                        ? 'Настроить доступ ID-карты'
                        : 'Добавить пустую ID-карту и настроить доступ'
                    }
                    disabled={!data.can_edit_id_card}
                    onClick={() => act('edit_id')}
                  />
                </Box>
              )}
            </Box>
          </Tooltip>
        </Stack.Item>
        <Stack.Item>
          <Box
            textAlign="center"
            fontSize={0.75}
            color={currItem ? 'label' : 'gray'}
            style={{
              overflow: 'hidden',
              textOverflow: 'ellipsis',
              whiteSpace: 'nowrap',
            }}
          >
            {currItem?.name || '—'}
          </Box>
        </Stack.Item>
        {slot === 'back' && !!currItem?.is_mod && (
          <Stack.Item>
            <Button
              fluid
              icon="cog"
              content="Модули"
              onClick={() => act('edit_mod')}
            />
          </Stack.Item>
        )}
      </Stack>
    </Stack.Item>
  );
};

function InventoryContents(
  props: {
    container: 'backpack' | 'belt';
    onAdd: (destination: InventoryDestination) => void;
  } & InventoryDragProps,
) {
  const { act, data } = useBackend<CustomOutfitData>();
  const { container } = props;
  const [parentPath, setParentPath] = useState<string | null>(null);
  const isBackpack = container === 'backpack';
  const items = (isBackpack ? data.backpack_items : data.belt_items) || [];
  const hasContainer = !!(isBackpack
    ? data.can_fill_backpack
    : data.can_fill_belt);
  const storage = data.outfit?.[isBackpack ? 'back' : 'belt'];
  const parent = items.find((item) => item.path === parentPath);
  const shownItems = parent ? parent.storage_items || [] : items;
  const removeAction = parent
    ? 'remove_storage_item'
    : isBackpack
      ? 'remove_backpack_item'
      : 'remove_belt_item';
  const params = parent ? { container, parent: parent.path } : {};

  return (
    <Section
      fill
      scrollable
      title={
        parent?.name || (isBackpack ? 'Содержимое рюкзака' : 'Содержимое пояса')
      }
      buttons={
        <>
          {parent && (
            <Button
              icon="arrow-left"
              tooltip="К списку предметов"
              onClick={() => setParentPath(null)}
            />
          )}
          <Button
            icon="plus"
            tooltip="Добавить предмет"
            disabled={!hasContainer || !storage?.path}
            onClick={() => {
              if (storage?.path) {
                props.onAdd({
                  container,
                  storage: storage.path,
                  parent: parent?.path,
                  name:
                    parent?.name ||
                    storage.name ||
                    (isBackpack ? 'Рюкзак' : 'Пояс'),
                });
              }
            }}
          />
        </>
      }
    >
      {!hasContainer && (
        <Box color="label">Выберите снаряжение в левом столбце.</Box>
      )}
      {!parent &&
        hasContainer &&
        props.dragged &&
        props.dragged.from !== container && (
          <InventoryDropTarget
            location={container}
            dragged={props.dragged}
            onDrop={props.onDrop}
          >
            <Box p={1} mb={1} textAlign="center">
              Положить сюда
            </Box>
          </InventoryDropTarget>
        )}
      {hasContainer && !shownItems.length && <Box color="label">Пусто</Box>}
      <Stack vertical>
        {shownItems.map((item) => (
          <Stack.Item key={item.path}>
            <Stack align="center">
              <Stack.Item>
                <InventoryDragSource
                  item={
                    parent ? undefined : { from: container, path: item.path }
                  }
                  setDragged={props.setDragged}
                >
                  <DmIcon
                    icon={item.icon}
                    icon_state={item.icon_state}
                    width="30px"
                    height="30px"
                  />
                </InventoryDragSource>
              </Stack.Item>
              <Stack.Item grow>
                {item.is_storage && !parent ? (
                  <Button
                    fluid
                    color="transparent"
                    textAlign="left"
                    icon="folder-open"
                    onClick={() => setParentPath(item.path)}
                  >
                    {item.name}
                  </Button>
                ) : (
                  item.name
                )}
              </Stack.Item>
              <Stack.Item color="label">×{item.count || 1}</Stack.Item>
              <Stack.Item>
                <Button
                  icon="minus"
                  tooltip="Убрать предметы"
                  onClick={() =>
                    act(removeAction, { ...params, ref: item.path })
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

function DraftReview(props: {
  changes: DraftChange[];
  canUndo: boolean;
  onUndo: () => void;
}) {
  return (
    <Section
      title={`Было → станет · ${props.changes.length}`}
      buttons={
        <Button
          icon="undo"
          disabled={!props.canUndo}
          tooltip="Отменить последнюю правку"
          onClick={props.onUndo}
        />
      }
    >
      <div style={{ maxHeight: '230px', overflowY: 'auto' }}>
        {!props.changes.length && <Box color="label">Изменений нет</Box>}
        {props.changes.map((change) => {
          const label =
            SLOT_ROWS.flat().find((slot) => slot.slot === change.label)?.name ||
            change.label;
          return (
            <Box key={change.id} mb={0.75}>
              <Box color="label">{label}</Box>
              <Box>
                <Box inline color="label">
                  {change.before || '—'}
                </Box>
                {' → '}
                <Box inline color="good">
                  {change.after || '—'}
                </Box>
              </Box>
            </Box>
          );
        })}
      </div>
    </Section>
  );
}
