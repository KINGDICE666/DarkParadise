import type { DragEvent, ReactNode } from 'react';

export type InventoryLocation =
  | 'l_hand'
  | 'r_hand'
  | 'l_pocket'
  | 'r_pocket'
  | 'backpack'
  | 'belt';

export type DraggedOutfitItem = {
  from: InventoryLocation;
  path: string;
};

export const movableSlots: Record<string, InventoryLocation | undefined> = {
  l_hand: 'l_hand',
  r_hand: 'r_hand',
  l_pocket: 'l_pocket',
  r_pocket: 'r_pocket',
};

export function InventoryDropTarget(props: {
  location?: InventoryLocation;
  dragged: DraggedOutfitItem | null;
  onDrop: (to: InventoryLocation) => void;
  children: ReactNode;
}) {
  const { location, dragged, onDrop, children } = props;
  const enabled = !!location && !!dragged && dragged.from !== location;
  const allowDrop = (event: DragEvent) => {
    if (enabled) {
      event.preventDefault();
      event.dataTransfer.dropEffect = 'move';
    }
  };
  return (
    <div
      style={{
        outline: enabled ? '1px dashed #85bac8' : undefined,
        borderRadius: '4px',
      }}
      onDragOver={allowDrop}
      onDrop={(event) => {
        if (enabled && location) {
          event.preventDefault();
          event.stopPropagation();
          onDrop(location);
        }
      }}
    >
      {children}
    </div>
  );
}

export function InventoryDragSource(props: {
  item?: DraggedOutfitItem;
  setDragged: (item: DraggedOutfitItem | null) => void;
  children: ReactNode;
}) {
  const { item, setDragged, children } = props;
  return (
    <div
      draggable={!!item}
      style={{ cursor: item ? 'grab' : undefined }}
      onDragStart={(event) => {
        if (item) {
          event.dataTransfer.effectAllowed = 'move';
          event.dataTransfer.setData('text/plain', item.path);
          setDragged(item);
        } else {
          event.preventDefault();
        }
      }}
      onDragEnd={() => setDragged(null)}
    >
      {children}
    </div>
  );
}
