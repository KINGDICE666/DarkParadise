import { storage } from 'common/storage';
import { useEffect, useRef, useState } from 'react';
import {
  Box,
  Button,
  Input,
  Modal,
  Section,
  Stack,
} from 'tgui-core/components';

type Preset = { name: string; json: string };
type Favorites = { implants: string[]; outfits: Preset[] };

const STORAGE_KEY = 'custom-equipment-favorites';

export function useOutfitFavorites() {
  const [favorites, setFavorites] = useState<Favorites>({
    implants: [],
    outfits: [],
  });
  const [ready, setReady] = useState(false);
  const current = useRef(favorites);
  useEffect(() => {
    let active = true;
    storage
      .get(STORAGE_KEY)
      .then((value) => {
        if (!active) {
          return;
        }
        const loaded = {
          implants: Array.isArray(value?.implants)
            ? value.implants.filter(
                (path): path is string => typeof path === 'string',
              )
            : [],
          outfits: Array.isArray(value?.outfits)
            ? value.outfits.filter(
                (preset): preset is Preset =>
                  typeof preset?.name === 'string' &&
                  typeof preset?.json === 'string',
              )
            : [],
        };
        current.current = loaded;
        setFavorites(loaded);
        setReady(true);
      })
      .catch(() => {
        if (active) {
          setReady(true);
        }
      });
    return () => {
      active = false;
    };
  }, []);

  const persist = (next: Favorites) => {
    current.current = next;
    setFavorites(next);
    void storage.set(STORAGE_KEY, next);
  };
  return {
    ...favorites,
    ready,
    toggleImplant: (path: string) => {
      const existing = current.current;
      persist({
        ...existing,
        implants: existing.implants.includes(path)
          ? existing.implants.filter((entry) => entry !== path)
          : [...existing.implants, path],
      });
    },
    saveOutfit: (name: string, json: string) => {
      const existing = current.current;
      persist({
        ...existing,
        outfits: [
          { name, json },
          ...existing.outfits.filter((preset) => preset.name !== name),
        ],
      });
    },
    removeOutfit: (name: string) => {
      const existing = current.current;
      persist({
        ...existing,
        outfits: existing.outfits.filter((preset) => preset.name !== name),
      });
    },
  };
}

export function OutfitFavorites(props: {
  outfits: Preset[];
  ready: boolean;
  saving: boolean;
  onSave: (name: string) => void;
  onLoad: (json: string) => void;
  onRemove: (name: string) => void;
  onClose: () => void;
}) {
  const [name, setName] = useState('');
  const cleanName = name.trim();
  const duplicate = props.outfits.some(
    (outfit) => outfit.name.toLowerCase() === cleanName.toLowerCase(),
  );
  const disabled = !props.ready || props.saving || !cleanName || duplicate;
  return (
    <Modal onEscape={props.onClose}>
      <Box width="450px" style={{ maxWidth: 'calc(100vw - 32px)' }}>
        <Section
          title="Избранные комплекты"
          buttons={
            <Button icon="times" tooltip="Закрыть" onClick={props.onClose} />
          }
        >
          <Stack mb={1}>
            <Stack.Item grow>
              <Input
                fluid
                maxLength={60}
                placeholder="Название комплекта"
                value={name}
                onChange={setName}
                onEnter={() => !disabled && props.onSave(cleanName)}
              />
            </Stack.Item>
            <Stack.Item>
              <Button
                icon="star"
                disabled={disabled}
                tooltip={
                  duplicate
                    ? 'Комплект с таким названием уже есть'
                    : 'Сохранить текущий черновик'
                }
                onClick={() => props.onSave(cleanName)}
              />
            </Stack.Item>
          </Stack>
          <div style={{ maxHeight: '50vh', overflowY: 'auto' }}>
            {!props.outfits.length && (
              <Box color="label">Избранных комплектов пока нет</Box>
            )}
            {props.outfits.map((preset) => (
              <Stack key={preset.name} align="center" mb={0.5}>
                <Stack.Item grow>
                  <Button
                    fluid
                    ellipsis
                    textAlign="left"
                    icon="folder-open"
                    tooltip="Загрузить комплект в черновик"
                    onClick={() => props.onLoad(preset.json)}
                  >
                    {preset.name}
                  </Button>
                </Stack.Item>
                <Stack.Item>
                  <Button.Confirm
                    color="transparent"
                    icon="trash"
                    tooltip="Удалить из избранного"
                    onClick={() => props.onRemove(preset.name)}
                  />
                </Stack.Item>
              </Stack>
            ))}
          </div>
        </Section>
      </Box>
    </Modal>
  );
}
