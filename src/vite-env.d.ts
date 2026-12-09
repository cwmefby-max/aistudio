/// <reference types="vite/client" />

declare module '*.dart?raw' {
  const content: string;
  export default content;
}
