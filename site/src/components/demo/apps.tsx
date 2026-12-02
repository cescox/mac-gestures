import { DISPLAY } from "./desktop/display";
import Document from "./desktop/Document";
import WebPage from "./desktop/WebPage";
import Window, {
  Tab,
  ToolbarAddress,
  ToolbarButton,
  ToolbarGroup,
  ToolbarSearch,
  ToolbarSpacer,
} from "./desktop/Window";

const centred = (width: number, height: number, top: number) => ({
  x: Math.round((DISPLAY.width - width) / 2),
  y: top,
  width,
  height,
});

const BROWSER = centred(1070, 675, 135);

const EDITOR = centred(950, 600, 180);

const SITES = {
  first: { title: "Apple Developer", url: "developer.apple.com" },
  next: { title: "Ars Technica", url: "arstechnica.com" },
};

export const safari = ({
  opened,
  reader,
}: { opened?: boolean; reader?: boolean } = {}) => {
  const front = opened ? SITES.next : SITES.first;

  return (
    <Window
      key="safari"
      frame={BROWSER}
      front
      title={front.title}
      toolbar={
        <>
          <ToolbarGroup count={2} />
          <ToolbarAddress url={front.url} />
          <ToolbarButton />
        </>
      }
      tabs={[
        <Tab key="first" title={SITES.first.title} active={!opened} />,
        opened ? <Tab key="next" title={SITES.next.title} active /> : null,
      ]}
    >
      <WebPage reader={reader} />
    </Window>
  );
};

export const notes = ({ dictating }: { dictating?: boolean } = {}) => (
  <Window
    key="notes"
    frame={EDITOR}
    front
    title="Notes"
    toolbar={
      <>
        <ToolbarButton />
        <ToolbarSpacer />
        <ToolbarSearch />
      </>
    }
  >
    <Document lines={5} dictating={dictating} />
  </Window>
);
