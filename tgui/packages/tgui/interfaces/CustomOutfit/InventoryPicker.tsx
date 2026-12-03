import { useEffect, useRef, useState } from 'react';
import {
  Box,
  Button,
  DmIcon,
  Icon,
  Input,
  Modal,
  NumberInput,
  Section,
  Stack,
} from 'tgui-core/components';
import type { BooleanLike } from 'tgui-core/react';
import { useBackend } from '../../backend';

type CatalogItem = {
  path: string;
  name: string;
  desc?: string;
  icon?: string;
  icon_state?: string;
};

type Selection = CatalogItem & { count: number };

export type InventoryDestination = {
  container: 'backpack' | 'belt';
  storage: string;
  parent?: string;
  name: string;
};

type CatalogRequest = {
  query: string;
  page: number;
  request: number;
};

type InventoryCatalogData = {
  inventory_catalog_page?: {
    request: number;
    items: CatalogItem[];
    has_more: BooleanLike;
  };
  inventory_item_limit: number;
};

let nextRequest = 0;

export function OutfitInventoryPicker(props: {
  destination: InventoryDestination;
  storedItems: { path: string; count?: number }[];
  onClose: () => void;
}) {
  const { act, data } = useBackend<InventoryCatalogData>();
  const { destination, storedItems, onClose } = props;
  const listRef = useRef<HTMLDivElement>(null);
  const [search, setSearch] = useState('');
  const [request, setRequest] = useState<CatalogRequest>(() => ({
    query: '',
    page: 1,
    request: ++nextRequest,
  }));
  const [selected, setSelected] = useState<Record<string, Selection>>({});
  const [selectedOnly, setSelectedOnly] = useState(false);
  const [previewPath, setPreviewPath] = useState('');

  useEffect(() => {
    const timer = setTimeout(
      () => act('search_inventory_catalog', request),
      150,
    );
    return () => clearTimeout(timer);
  }, [act, request]);

  const page =
    data.inventory_catalog_page?.request === request.request
      ? data.inventory_catalog_page
      : undefined;
  const selections = Object.values(selected);
  const items = selectedOnly ? selections : page?.items || [];
  const preview = items.find((item) => item.path === previewPath) || items[0];
  const selection = preview && selected[preview.path];
  const remainingFor = (path: string) => {
    const stored = storedItems.find((item) => item.path === path);
    return data.inventory_item_limit - (stored ? (stored.count ?? 1) : 0);
  };
  const total = selections.reduce((sum, item) => sum + item.count, 0);
  const exceedsLimit = selections.some(
    (item) => item.count > remainingFor(item.path),
  );
  const changePage = (query: string, page: number) => {
    setRequest({ query, page, request: ++nextRequest });
    setPreviewPath('');
    listRef.current?.scrollTo(0, 0);
  };

  return (
    <Modal onEscape={onClose}>
      <Box
        width="690px"
        style={{
          maxWidth: 'calc(100vw - 32px)',
          maxHeight: 'calc(100vh - 24px)',
          overflowY: 'auto',
        }}
      >
        <Section
          title={`Выбор предметов · ${destination.name}`}
          buttons={<Button icon="times" tooltip="Закрыть" onClick={onClose} />}
        >
          <Input
            fluid
            autoFocus
            placeholder="Поиск по названию или пути предмета"
            value={search}
            onChange={(value) => {
              const query = value.slice(0, 128);
              setSearch(query);
              setSelectedOnly(false);
              changePage(query.trim(), 1);
            }}
          />
          <Stack my={1} align="center">
            <Stack.Item grow>
              <Button
                selected={!selectedOnly}
                onClick={() => setSelectedOnly(false)}
              >
                Каталог
              </Button>
              <Button
                selected={selectedOnly}
                onClick={() => setSelectedOnly(true)}
              >
                Выбранные ({selections.length})
              </Button>
            </Stack.Item>
            {!selectedOnly && (
              <Stack.Item>
                <Button
                  icon="chevron-left"
                  tooltip="Предыдущая страница"
                  disabled={request.page <= 1}
                  onClick={() => changePage(request.query, request.page - 1)}
                />
                <Box inline mx={0.75} color="label">
                  {request.page}
                </Box>
                <Button
                  icon="chevron-right"
                  tooltip="Следующая страница"
                  disabled={!page?.has_more}
                  onClick={() => changePage(request.query, request.page + 1)}
                />
              </Stack.Item>
            )}
          </Stack>
          <Stack height="min(48vh, 360px)">
            <Stack.Item grow basis={0}>
              <div
                ref={listRef}
                role="region"
                aria-label="Список предметов"
                tabIndex={0}
                style={{
                  height: '100%',
                  overflowY: 'auto',
                  scrollbarGutter: 'stable',
                  paddingRight: '4px',
                }}
              >
                {!items.length && (
                  <Box color="label">
                    {selectedOnly
                      ? 'Выберите предметы в каталоге'
                      : page
                        ? 'Предметы не найдены'
                        : 'Загрузка каталога…'}
                  </Box>
                )}
                {items.map((item) => {
                  const picked = selected[item.path];
                  return (
                    <div
                      key={item.path}
                      onMouseEnter={() => setPreviewPath(item.path)}
                      onFocus={() => setPreviewPath(item.path)}
                    >
                      <Button
                        fluid
                        ellipsis
                        mb={0.25}
                        selected={!!picked}
                        icon={picked ? 'check-square' : 'square'}
                        disabled={!picked && remainingFor(item.path) < 1}
                        textAlign="left"
                        onClick={() => {
                          setPreviewPath(item.path);
                          setSelected((current) => {
                            const next = { ...current };
                            if (next[item.path]) {
                              delete next[item.path];
                            } else {
                              next[item.path] = { ...item, count: 1 };
                            }
                            return next;
                          });
                        }}
                      >
                        {picked ? `${item.name} ×${picked.count}` : item.name}
                      </Button>
                    </div>
                  );
                })}
              </div>
            </Stack.Item>
            <Stack.Item basis="220px">
              <Section fill scrollable title="Предпросмотр">
                {preview && (
                  <Stack vertical>
                    <Stack.Item align="center">
                      <DmIcon
                        key={preview.path}
                        icon={preview.icon || ''}
                        icon_state={preview.icon_state || ''}
                        width="80px"
                        height="80px"
                        fallback={
                          <Icon name="box-open" size={3} color="label" />
                        }
                        style={{ imageRendering: 'pixelated' }}
                      />
                    </Stack.Item>
                    <Stack.Item bold>{preview.name}</Stack.Item>
                    {!!preview.desc && <Stack.Item>{preview.desc}</Stack.Item>}
                    <Stack.Item
                      color="label"
                      style={{ overflowWrap: 'anywhere' }}
                    >
                      {preview.path}
                    </Stack.Item>
                    {selection && (
                      <Stack.Item>
                        <Stack align="center">
                          <Stack.Item grow>Количество</Stack.Item>
                          <Stack.Item>
                            <NumberInput
                              value={selection.count}
                              minValue={1}
                              maxValue={Math.max(
                                1,
                                remainingFor(selection.path),
                              )}
                              width="60px"
                              step={1}
                              onChange={(count) =>
                                setSelected((current) => ({
                                  ...current,
                                  [selection.path]: { ...selection, count },
                                }))
                              }
                            />
                          </Stack.Item>
                        </Stack>
                      </Stack.Item>
                    )}
                  </Stack>
                )}
              </Section>
            </Stack.Item>
          </Stack>
          {exceedsLimit && (
            <Box color="average" mt={1}>
              Уменьшите количество предметов в выбранном наборе.
            </Box>
          )}
          <Button
            fluid
            mt={1}
            icon="plus"
            color="good"
            disabled={!total || exceedsLimit}
            content={total ? `Добавить (${total})` : 'Добавить'}
            onClick={() => {
              act('add_inventory_items', {
                container: destination.container,
                storage: destination.storage,
                parent: destination.parent,
                items: selections.map(({ path, count }) => ({ path, count })),
              });
              onClose();
            }}
          />
        </Section>
      </Box>
    </Modal>
  );
}
