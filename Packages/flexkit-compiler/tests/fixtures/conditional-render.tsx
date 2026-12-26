function ConditionalView(props) {
  const [visible, setVisible] = FlexKit.useState(true);

  return (
    <View style={styles.container}>
      <Text style={styles.header}>{props.title}</Text>
      {props.showIcon && <Image src={props.iconUrl} style={styles.icon} />}
      {visible ? <Text style={styles.detail}>{props.detail}</Text> : null}
      <Button title="Toggle" onPress={() => setVisible(!visible)} />
    </View>
  );
}

const styles = FlexKit.StyleSheet.create({
  container: { padding: 16 },
  header: { fontSize: 20, fontWeight: 'bold' },
  icon: { width: 48, height: 48 },
  detail: { fontSize: 14, color: '#666' },
});
